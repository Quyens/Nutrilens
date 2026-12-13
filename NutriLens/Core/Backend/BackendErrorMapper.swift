//
//  BackendErrorMapper.swift
//  NutriLens
//
//  Maps Supabase SDK / HTTP / Network errors to domain AuthError and AppError
//  with sensitive-token redaction for safe logging.
//

import Foundation

public enum BackendErrorMapper {
    /// Redacts bearer tokens, JWTs, passwords, and API keys from log messages.
    public static func redactSensitive(_ message: String) -> String {
        var redacted = message
        let patterns = [
            #"eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+"#,
            #"Bearer\s+[A-Za-z0-9._-]+"#,
            #"sb_[a-z]+_[A-Za-z0-9_-]+"#,
            #"password=[^&\s]+"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let range = NSRange(redacted.startIndex..<redacted.endIndex, in: redacted)
                redacted = regex.stringByReplacingMatches(in: redacted, options: [], range: range, withTemplate: "[REDACTED]")
            }
        }
        return redacted
    }

    public static func isNetworkOrHostError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            let networkCodes: Set<Int> = [
                NSURLErrorNotConnectedToInternet,
                NSURLErrorCannotFindHost,
                NSURLErrorCannotConnectToHost,
                NSURLErrorDNSLookupFailed,
                NSURLErrorNetworkConnectionLost,
                NSURLErrorTimedOut,
                NSURLErrorInternationalRoamingOff,
                NSURLErrorDataNotAllowed,
                NSURLErrorSecureConnectionFailed
            ]
            if networkCodes.contains(nsError.code) {
                return true
            }
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error,
           isNetworkOrHostError(underlying) {
            return true
        }
        let lower = error.localizedDescription.lowercased()
        let indicators = [
            "network", "offline", "timed out", "internet",
            "hostname", "could not find", "could not connect", "dns",
            "máy chủ", "ngoại tuyến", "kết nối"
        ]
        return indicators.contains(where: { lower.contains($0) })
    }

    public static func mapAuthError(_ error: Error) -> AuthError {
        if let authError = error as? AuthError {
            return authError
        }
        let raw = error.localizedDescription
        let lower = raw.lowercased()
        AppLogger.security.error("Supabase Auth error: \(redactSensitive(raw))")

        if isNetworkOrHostError(error) {
            return .networkUnavailable
        }
        if lower.contains("invalid login credentials") || lower.contains("invalid_credentials") {
            return .wrongPassword
        }
        if lower.contains("already registered") || lower.contains("user_already_exists") || lower.contains("email already") {
            return .emailAlreadyInUse
        }
        if lower.contains("email not confirmed") {
            return .unauthorized
        }
        if lower.contains("expired") || lower.contains("refresh_token_not_found") {
            return .sessionExpired
        }
        if lower.contains("rate limit") || lower.contains("too many requests") {
            return .backendUnavailable(message: "Bạn đã thực hiện quá nhiều yêu cầu. Vui lòng thử lại sau ít phút.")
        }
        return .backendUnavailable(message: "Không thể xác thực tài khoản. Vui lòng kiểm tra thông tin và thử lại.")
    }

    public static func mapDataError(_ error: Error, context: String) -> AppError {
        if let appError = error as? AppError {
            return appError
        }
        let raw = error.localizedDescription
        AppLogger.data.error("Backend \(context) error: \(redactSensitive(raw))")
        return .dataPersistenceFailed("Lỗi đồng bộ (\(context)): \(redactSensitive(raw))")
    }
}
