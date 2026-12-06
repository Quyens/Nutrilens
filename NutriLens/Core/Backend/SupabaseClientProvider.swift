//
//  SupabaseClientProvider.swift
//  NutriLens
//
//  Configures and provides the official SupabaseClient using Keychain-backed
//  session storage, plus private food-image storage helpers.
//

import Foundation
import CryptoKit
import Supabase

/// Stores Supabase Auth session tokens securely in the iOS Keychain.
public final class KeychainSupabaseAuthStorage: AuthLocalStorage, @unchecked Sendable {
    private let keychain: KeychainServiceProtocol
    private let keyPrefix = "com.nutrilens.supabase.auth."

    public init(keychain: KeychainServiceProtocol = KeychainService.shared) {
        self.keychain = keychain
    }

    public func store(key: String, value: Data) throws {
        try keychain.save(key: keyPrefix + key, data: value)
    }

    public func retrieve(key: String) throws -> Data? {
        try keychain.read(key: keyPrefix + key)
    }

    public func remove(key: String) throws {
        try keychain.delete(key: keyPrefix + key)
    }
}

public final class SupabaseClientProvider: @unchecked Sendable {
    public let configuration: SupabaseConfiguration
    public let client: SupabaseClient?

    public var isAvailable: Bool {
        client != nil
    }

    public init(
        configuration: SupabaseConfiguration = .loadFromEnvironment(),
        keychain: KeychainServiceProtocol = KeychainService.shared
    ) {
        self.configuration = configuration
        if configuration.isConfigured,
           let url = configuration.url,
           let key = configuration.publishableKey {
            let options = SupabaseClientOptions(
                auth: .init(
                    storage: KeychainSupabaseAuthStorage(keychain: keychain),
                    redirectToURL: configuration.redirectURL,
                    autoRefreshToken: true
                )
            )
            self.client = SupabaseClient(supabaseURL: url, supabaseKey: key, options: options)
            AppLogger.security.info("SupabaseClient initialized: \(configuration.description)")
        } else {
            self.client = nil
            AppLogger.security.info("SupabaseClient running in offline/unconfigured mode: \(configuration.description)")
        }
    }
}

// MARK: - Phase K: Private Food Image Storage Service
public enum FoodImageStorageError: LocalizedError, Equatable {
    case backendUnavailable
    case unauthenticated
    case fileTooLarge(Int)
    case unsupportedMimeType(String)
    case uploadFailed(String)

    public var errorDescription: String? {
        switch self {
        case .backendUnavailable:
            return "Dịch vụ lưu trữ đám mây chưa được cấu hình."
        case .unauthenticated:
            return "Vui lòng đăng nhập để đồng bộ ảnh bữa ăn riêng tư."
        case .fileTooLarge(let bytes):
            return "Ảnh vượt quá giới hạn 10 MB (\(bytes / 1_048_576) MB)."
        case .unsupportedMimeType(let mime):
            return "Định dạng ảnh không được hỗ trợ: \(mime)."
        case .uploadFailed(let msg):
            return "Không thể tải ảnh lên: \(msg)"
        }
    }
}

public protocol FoodImageStorageServiceProtocol: Sendable {
    func uploadPrivateMealImage(
        data: Data,
        userId: UUID,
        mealId: UUID,
        imageId: UUID,
        mimeType: String
    ) async throws -> String
    func downloadPrivateMealImage(storagePath: String) async throws -> Data
    func deletePrivateMealImage(storagePath: String) async throws
}

public final class SupabaseFoodImageStorageService: FoodImageStorageServiceProtocol, @unchecked Sendable {
    public static let bucketName = "food-images"
    public static let maxByteSize = 10_485_760 // 10 MB
    public static let allowedMimeTypes: Set<String> = ["image/jpeg", "image/png", "image/heic"]

    private let clientProvider: SupabaseClientProvider

    public init(clientProvider: SupabaseClientProvider) {
        self.clientProvider = clientProvider
    }

    public static func buildStoragePath(userId: UUID, mealId: UUID, imageId: UUID, mimeType: String) -> String {
        let ext: String
        switch mimeType {
        case "image/png": ext = "png"
        case "image/heic": ext = "heic"
        default: ext = "jpg"
        }
        return "\(userId.uuidString.lowercased())/\(mealId.uuidString.lowercased())/\(imageId.uuidString.lowercased()).\(ext)"
    }

    public func uploadPrivateMealImage(
        data: Data,
        userId: UUID,
        mealId: UUID,
        imageId: UUID,
        mimeType: String = "image/jpeg"
    ) async throws -> String {
        guard let client = clientProvider.client else {
            throw FoodImageStorageError.backendUnavailable
        }
        guard Self.allowedMimeTypes.contains(mimeType) else {
            throw FoodImageStorageError.unsupportedMimeType(mimeType)
        }
        guard data.count > 0, data.count <= Self.maxByteSize else {
            throw FoodImageStorageError.fileTooLarge(data.count)
        }

        let path = Self.buildStoragePath(userId: userId, mealId: mealId, imageId: imageId, mimeType: mimeType)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()

        // Bounded retry (up to 3 attempts)
        var lastError: Error?
        for attempt in 1...3 {
            do {
                _ = try await client.storage
                    .from(Self.bucketName)
                    .upload(
                        path,
                        data: data,
                        options: FileOptions(contentType: mimeType, upsert: true)
                    )

                let metaPayload = FoodImageMetadataDTO(
                    id: imageId,
                    userId: userId,
                    mealId: mealId,
                    storageBucket: Self.bucketName,
                    storagePath: path,
                    mimeType: mimeType,
                    byteSize: data.count,
                    sha256: digest
                )
                try await client
                    .from("food_images_metadata")
                    .upsert(metaPayload)
                    .execute()
                return path
            } catch {
                lastError = error
                if attempt < 3 {
                    try? await Task.sleep(nanoseconds: UInt64(attempt) * 500_000_000)
                }
            }
        }
        throw FoodImageStorageError.uploadFailed(BackendErrorMapper.redactSensitive(lastError?.localizedDescription ?? "Unknown"))
    }

    public func downloadPrivateMealImage(storagePath: String) async throws -> Data {
        guard let client = clientProvider.client else {
            throw FoodImageStorageError.backendUnavailable
        }
        return try await client.storage
            .from(Self.bucketName)
            .download(path: storagePath)
    }

    public func deletePrivateMealImage(storagePath: String) async throws {
        guard let client = clientProvider.client else {
            throw FoodImageStorageError.backendUnavailable
        }
        _ = try await client.storage
            .from(Self.bucketName)
            .remove(paths: [storagePath])
        try await client
            .from("food_images_metadata")
            .update(["deleted_at": ISO8601DateFormatter().string(from: Date())])
            .eq("storage_path", value: storagePath)
            .execute()
    }
}

private struct FoodImageMetadataDTO: Codable, Sendable {
    let id: UUID
    let userId: UUID
    let mealId: UUID
    let storageBucket: String
    let storagePath: String
    let mimeType: String
    let byteSize: Int
    let sha256: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case mealId = "meal_id"
        case storageBucket = "storage_bucket"
        case storagePath = "storage_path"
        case mimeType = "mime_type"
        case byteSize = "byte_size"
        case sha256
    }
}
