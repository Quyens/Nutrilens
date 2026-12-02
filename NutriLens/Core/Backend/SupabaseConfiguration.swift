//
//  SupabaseConfiguration.swift
//  NutriLens
//
//  Client-safe environment configuration for Supabase.
//  Reads SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY from ProcessInfo or Info.plist.
//  Never embeds service_role keys, database passwords, or private secrets.
//

import Foundation

public struct SupabaseConfiguration: Sendable, Equatable, CustomStringConvertible {
    public let url: URL?
    public let publishableKey: String?
    public let redirectURL: URL?

    public var isConfigured: Bool {
        guard let url, let key = publishableKey else { return false }
        let urlStr = url.absoluteString
        return url.scheme == "https"
            && !urlStr.contains("YOUR_PROJECT_REF")
            && !key.isEmpty
            && !key.contains("YOUR_SUPABASE")
    }

    public init(url: URL?, publishableKey: String?, redirectURL: URL? = URL(string: "nutrilens://auth-callback")) {
        self.url = url
        self.publishableKey = publishableKey
        self.redirectURL = redirectURL
    }

    public static func loadFromEnvironment(
        processInfo: ProcessInfo = .processInfo,
        bundle: Bundle = .main
    ) -> SupabaseConfiguration {
        let env = processInfo.environment
        let rawURL = Self.nonPlaceholder(env["SUPABASE_URL"])
            ?? Self.nonPlaceholder(bundle.object(forInfoDictionaryKey: "SUPABASE_URL") as? String)
        let rawKey = Self.nonPlaceholder(env["SUPABASE_PUBLISHABLE_KEY"])
            ?? Self.nonPlaceholder(bundle.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String)
        let rawRedirect = Self.nonPlaceholder(env["SUPABASE_REDIRECT_URL"])
            ?? Self.nonPlaceholder(bundle.object(forInfoDictionaryKey: "SUPABASE_REDIRECT_URL") as? String)
            ?? "nutrilens://auth-callback"

        let parsedURL = rawURL.flatMap { URL(string: $0) }
        let parsedRedirect = URL(string: rawRedirect)
        return SupabaseConfiguration(url: parsedURL, publishableKey: rawKey, redirectURL: parsedRedirect)
    }

    private static func nonPlaceholder(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              !trimmed.hasPrefix("$("),
              !trimmed.contains("YOUR_PROJECT_REF"),
              !trimmed.contains("YOUR_SUPABASE") else {
            return nil
        }
        return trimmed
    }

    /// Redacted description to prevent accidental secret logging
    public var description: String {
        let host = url?.host ?? "unconfigured"
        let keyStatus = publishableKey == nil ? "missing" : "configured(redacted)"
        return "SupabaseConfiguration(host: \(host), key: \(keyStatus), isConfigured: \(isConfigured))"
    }
}
