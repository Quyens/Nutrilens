//
//  WikimediaFoodImageService.swift
//  NutriLens
//
//  Fetches dish-accurate Vietnamese food photography from the free Wikimedia Commons API
//  (no API key required) with two-tier caching (UserDefaults URL cache + URLCache + NSCache)
//  and graceful offline fallback.
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

public final class WikimediaFoodImageService: @unchecked Sendable {
    public static let shared = WikimediaFoodImageService()

    private let session: URLSession
    private let userDefaults: UserDefaults
    private let urlCacheKey = "com.nutrilens.wikimedia.imageUrlCache.v1"
    private let lock = NSLock()
    private var resolvedURLMap: [String: CachedImageURLEntry] = [:]
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
    private let memoryImageCache = NSCache<NSString, UIImage>()

    private struct CachedImageURLEntry: Codable {
        let urlString: String?
        let cachedAt: Date
    }

    private struct WikimediaSearchResponse: Decodable {
        let query: QueryPayload?

        struct QueryPayload: Decodable {
            let pages: [String: Page]?
        }

        struct Page: Decodable {
            let index: Int?
            let title: String?
            let imageinfo: [ImageInfo]?
        }

        struct ImageInfo: Decodable {
            let thumburl: String?
            let url: String?
            let mime: String?
        }
    }

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults

        let diskCache = URLCache(
            memoryCapacity: 20 * 1024 * 1024,
            diskCapacity: 60 * 1024 * 1024,
            diskPath: "NutriLensWikimediaImages"
        )
        let config = URLSessionConfiguration.default
        config.urlCache = diskCache
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 10
        config.httpAdditionalHeaders = [
            "User-Agent": "NutriLens-iOS/1.0 (https://github.com/Quyens/Nutrilens)"
        ]
        self.session = URLSession(configuration: config)
        self.memoryImageCache.countLimit = 80

        if let data = userDefaults.data(forKey: urlCacheKey),
           let decoded = try? JSONDecoder().decode([String: CachedImageURLEntry].self, from: data) {
            self.resolvedURLMap = decoded
        }
    }

    public func cachedMemoryImage(for slug: String) -> UIImage? {
        memoryImageCache.object(forKey: slug as NSString)
    }

    public func loadImage(for dish: VietnameseDishProfile) async -> UIImage? {
        if let cached = memoryImageCache.object(forKey: dish.slug as NSString) {
            return cached
        }

        let existingTask: Task<UIImage?, Never>? = {
            lock.lock()
            defer { lock.unlock() }
            return inFlightTasks[dish.slug]
        }()

        if let existingTask {
            return await existingTask.value
        }

        let task = Task<UIImage?, Never> { [weak self] in
            guard let self else { return nil }
            defer {
                self.lock.lock()
                self.inFlightTasks.removeValue(forKey: dish.slug)
                self.lock.unlock()
            }

            guard let imageURL = await self.resolveImageURL(for: dish) else {
                return nil
            }

            var request = URLRequest(url: imageURL)
            request.cachePolicy = .returnCacheDataElseLoad
            request.setValue("NutriLens-iOS/1.0 (https://github.com/Quyens/Nutrilens)", forHTTPHeaderField: "User-Agent")

            do {
                let (data, response) = try await self.session.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let image = UIImage(data: data) else {
                    return nil
                }
                self.memoryImageCache.setObject(image, forKey: dish.slug as NSString)
                return image
            } catch {
                return nil
            }
        }

        lock.lock()
        inFlightTasks[dish.slug] = task
        lock.unlock()

        return await task.value
    }

    private func resolveImageURL(for dish: VietnameseDishProfile) async -> URL? {
        // 1. Check persisted URL cache (TTL 7 days for hits, 1 day for misses)
        let cachedEntry: CachedImageURLEntry? = {
            lock.lock()
            defer { lock.unlock() }
            return resolvedURLMap[dish.slug]
        }()

        if let entry = cachedEntry {
            let age = Date().timeIntervalSince(entry.cachedAt)
            if let str = entry.urlString, age < 7 * 24 * 3600, let url = URL(string: str) {
                return url
            }
            if entry.urlString == nil, age < 24 * 3600 {
                return nil
            }
        }

        // 2. Query Wikimedia Commons API with clean Vietnamese / English food terms
        let queries = buildSearchQueries(for: dish)
        for query in queries {
            if let url = await queryWikimedia(searchTerm: query) {
                saveCachedURL(url.absoluteString, for: dish.slug)
                return url
            }
        }

        saveCachedURL(nil, for: dish.slug)
        return nil
    }

    private func buildSearchQueries(for dish: VietnameseDishProfile) -> [String] {
        let slugWords = dish.slug.replacingOccurrences(of: "_", with: " ")
        return [
            slugWords,
            dish.vietnameseName,
            dish.englishName
        ]
    }

    private func queryWikimedia(searchTerm: String) async -> URL? {
        var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php")
        components?.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "search"),
            URLQueryItem(name: "gsrsearch", value: searchTerm),
            URLQueryItem(name: "gsrnamespace", value: "6"),
            URLQueryItem(name: "gsrlimit", value: "6"),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url|mime"),
            URLQueryItem(name: "iiurlwidth", value: "600"),
            URLQueryItem(name: "format", value: "json")
        ]

        guard let apiURL = components?.url else { return nil }
        var request = URLRequest(url: apiURL)
        request.setValue("NutriLens-iOS/1.0 (https://github.com/Quyens/Nutrilens)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                return nil
            }

            let decoded = try JSONDecoder().decode(WikimediaSearchResponse.self, from: data)
            let pages = decoded.query?.pages?.values.sorted { ($0.index ?? 999) < ($1.index ?? 999) } ?? []

            for page in pages {
                let titleLower = (page.title ?? "").lowercased()
                if titleLower.contains("map") || titleLower.contains("logo") || titleLower.contains("flag") {
                    continue
                }
                guard let info = page.imageinfo?.first,
                      let mime = info.mime?.lowercased(),
                      mime == "image/jpeg" || mime == "image/png" else {
                    continue
                }
                if let thumb = info.thumburl, let url = URL(string: thumb) {
                    return url
                }
                if let raw = info.url, let url = URL(string: raw) {
                    return url
                }
            }
            return nil
        } catch {
            AppLogger.general.warning("Wikimedia lookup failed for '\(searchTerm)': \(error.localizedDescription)")
            return nil
        }
    }

    private func saveCachedURL(_ urlString: String?, for slug: String) {
        lock.lock()
        resolvedURLMap[slug] = CachedImageURLEntry(urlString: urlString, cachedAt: Date())
        let snapshot = resolvedURLMap
        lock.unlock()

        if let data = try? JSONEncoder().encode(snapshot) {
            userDefaults.set(data, forKey: urlCacheKey)
        }
    }
}
