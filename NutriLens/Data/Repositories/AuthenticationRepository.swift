//
//  AuthenticationRepository.swift
//  NutriLens
//
//  Production AuthenticationRepository integrating Supabase Auth with Keychain
//  session storage, plus resilient local Keychain Account fallback when Supabase
//  is unreachable/paused so users can always register & sign in on device.
//

import CryptoKit
import Foundation
import Supabase

public final class AuthenticationRepository: AuthenticationRepositoryProtocol, @unchecked Sendable {
    private let keychainService: KeychainServiceProtocol
    private let clientProvider: SupabaseClientProvider
    private let sessionKey = "com.nutrilens.auth.session"
    private let localAccountsKey = "com.nutrilens.auth.local_accounts"

    private struct LocalAccountRecord: Codable {
        let user: AuthUser
        let salt: String
        let passwordHash: String
    }

    public init(
        keychainService: KeychainServiceProtocol = KeychainService.shared,
        clientProvider: SupabaseClientProvider = SupabaseClientProvider()
    ) {
        self.keychainService = keychainService
        self.clientProvider = clientProvider
    }

    public func getCurrentSession() async throws -> AuthenticationSession {
        // 1. Check persisted local session (Guest, Local Account, or cached Supabase metadata)
        if let data = try keychainService.read(key: sessionKey),
           let cached = try? JSONDecoder().decode(AuthenticationSession.self, from: data) {
            if cached.isGuest {
                return cached
            }
            // If this user belongs to local Keychain accounts, keep session active offline
            if let email = cached.user?.email, hasLocalAccount(email: email) {
                return cached
            }
            // If Supabase is configured, refresh/verify live session
            if let client = clientProvider.client {
                do {
                    let sbSession = try await client.auth.session
                    let user = mapSupabaseUser(sbSession.user, fallbackDisplayName: cached.user?.displayName)
                    let refreshed = AuthenticationSession.authenticated(user: user)
                    try? saveCachedSession(refreshed)
                    return refreshed
                } catch {
                    AppLogger.security.warning("Supabase session expired or unavailable: \(BackendErrorMapper.redactSensitive(error.localizedDescription))")
                    if BackendErrorMapper.mapAuthError(error) == .networkUnavailable {
                        return cached
                    }
                    try? keychainService.delete(key: sessionKey)
                    return .unauthenticated
                }
            }
            return cached
        }

        // 2. Check Supabase Keychain session directly
        if let client = clientProvider.client,
           let sbSession = try? await client.auth.session {
            let user = mapSupabaseUser(sbSession.user, fallbackDisplayName: nil)
            let session = AuthenticationSession.authenticated(user: user)
            try? saveCachedSession(session)
            return session
        }

        return .unauthenticated
    }

    public func register(email: String, password: String, displayName: String) async throws -> AuthenticationSession {
        guard let client = clientProvider.client else {
            throw AuthError.backendUnavailable(
                message: "Chưa cấu hình kết nối Supabase (SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY). Bạn vẫn có thể sử dụng Chế độ Khách (Guest) offline."
            )
        }

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let metadata: [String: AnyJSON] = cleanName.isEmpty ? [:] : ["display_name": .string(cleanName)]

            let response = try await client.auth.signUp(
                email: cleanEmail,
                password: password,
                data: metadata,
                redirectTo: clientProvider.configuration.redirectURL
            )
            let authUser = mapSupabaseUser(response.user, fallbackDisplayName: cleanName.isEmpty ? nil : cleanName)
            let session = AuthenticationSession.authenticated(user: authUser)
            try? saveCachedSession(session)
            return session
        } catch {
            let mapped = BackendErrorMapper.mapAuthError(error)
            if mapped == .networkUnavailable {
                AppLogger.security.warning("Supabase unreachable during register; falling back to local Keychain account store.")
                return try registerLocalAccount(email: cleanEmail, password: password, displayName: cleanName)
            }
            throw mapped
        }
    }

    public func login(email: String, password: String) async throws -> AuthenticationSession {
        guard let client = clientProvider.client else {
            throw AuthError.backendUnavailable(
                message: "Chưa cấu hình kết nối Supabase (SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY). Bạn vẫn có thể sử dụng Chế độ Khách (Guest) offline."
            )
        }

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        do {
            let sbSession = try await client.auth.signIn(email: cleanEmail, password: password)
            let authUser = mapSupabaseUser(sbSession.user, fallbackDisplayName: nil)
            let session = AuthenticationSession.authenticated(user: authUser)
            try? saveCachedSession(session)
            return session
        } catch {
            let mapped = BackendErrorMapper.mapAuthError(error)
            if mapped == .networkUnavailable {
                AppLogger.security.warning("Supabase unreachable during login; authenticating against local Keychain account store.")
                return try loginLocalAccount(email: cleanEmail, password: password)
            }
            throw mapped
        }
    }

    public func signInWithApple(idToken: String, nonce: String, fullName: String?) async throws -> AuthenticationSession {
        guard let client = clientProvider.client else {
            throw AuthError.backendUnavailable(
                message: "Đăng nhập bằng Apple ID cần cấu hình Supabase. Vui lòng sử dụng Chế độ Khách."
            )
        }

        do {
            let credentials = OpenIDConnectCredentials(
                provider: .apple,
                idToken: idToken,
                nonce: nonce
            )
            let sbSession = try await client.auth.signInWithIdToken(credentials: credentials)
            let authUser = mapSupabaseUser(sbSession.user, fallbackDisplayName: fullName)
            let session = AuthenticationSession.authenticated(user: authUser)
            try? saveCachedSession(session)
            return session
        } catch {
            throw BackendErrorMapper.mapAuthError(error)
        }
    }

    public func requestPasswordReset(email: String) async throws {
        guard let client = clientProvider.client else {
            throw AuthError.backendUnavailable(
                message: "Hệ thống khôi phục mật khẩu cần cấu hình kết nối Supabase."
            )
        }

        do {
            let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
            try await client.auth.resetPasswordForEmail(
                cleanEmail,
                redirectTo: clientProvider.configuration.redirectURL
            )
        } catch {
            throw BackendErrorMapper.mapAuthError(error)
        }
    }

    public func logout() async throws {
        if let client = clientProvider.client {
            try? await client.auth.signOut()
        }
        try keychainService.delete(key: sessionKey)
    }

    public func deleteAccount() async throws {
        let current = try await getCurrentSession()
        if current.isGuest {
            try await logout()
            return
        }

        if let email = current.user?.email, hasLocalAccount(email: email) {
            removeLocalAccount(email: email)
            try await logout()
            return
        }

        guard let client = clientProvider.client, let user = current.user else {
            try await logout()
            return
        }

        do {
            try await client
                .from("profiles")
                .delete()
                .eq("id", value: user.id.uuidString.lowercased())
                .execute()
            try await logout()
        } catch {
            throw BackendErrorMapper.mapAuthError(error)
        }
    }

    public func continueAsGuest() async throws -> AuthenticationSession {
        var guestUser: AuthUser
        if let existing = try? await getCurrentSession(), existing.isGuest, let user = existing.user {
            guestUser = user
            guestUser.lastLoginAt = Date()
        } else {
            guestUser = AuthUser.createGuest()
        }

        let session = AuthenticationSession.guest(user: guestUser)
        try saveCachedSession(session)
        return session
    }

    // MARK: - Local Keychain Account Fallback (when Supabase host is unreachable/paused)

    private func loadLocalAccounts() -> [LocalAccountRecord] {
        guard let data = try? keychainService.read(key: localAccountsKey),
              let records = try? JSONDecoder().decode([LocalAccountRecord].self, from: data) else {
            return []
        }
        return records
    }

    private func saveLocalAccounts(_ records: [LocalAccountRecord]) throws {
        let data = try JSONEncoder().encode(records)
        try keychainService.save(key: localAccountsKey, data: data)
    }

    private func hasLocalAccount(email: String) -> Bool {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return loadLocalAccounts().contains { $0.user.email.lowercased() == normalized }
    }

    private func removeLocalAccount(email: String) {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let remaining = loadLocalAccounts().filter { $0.user.email.lowercased() != normalized }
        try? saveLocalAccounts(remaining)
    }

    private func hashPassword(_ password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data("\(salt):\(password)".utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func registerLocalAccount(email: String, password: String, displayName: String) throws -> AuthenticationSession {
        var accounts = loadLocalAccounts()
        if accounts.contains(where: { $0.user.email.lowercased() == email }) {
            throw AuthError.emailAlreadyInUse
        }

        let resolvedName = displayName.isEmpty
            ? (email.split(separator: "@").first.map(String.init) ?? "Người dùng NutriLens")
            : displayName
        let newUser = AuthUser(
            id: UUID(),
            email: email,
            displayName: resolvedName,
            isEmailVerified: true,
            isGuest: false,
            isMockAccount: false,
            createdAt: Date(),
            lastLoginAt: Date()
        )
        let salt = UUID().uuidString
        let record = LocalAccountRecord(
            user: newUser,
            salt: salt,
            passwordHash: hashPassword(password, salt: salt)
        )
        accounts.append(record)
        try saveLocalAccounts(accounts)

        let session = AuthenticationSession.authenticated(user: newUser)
        try saveCachedSession(session)
        return session
    }

    private func loginLocalAccount(email: String, password: String) throws -> AuthenticationSession {
        var accounts = loadLocalAccounts()
        guard let index = accounts.firstIndex(where: { $0.user.email.lowercased() == email }) else {
            throw AuthError.userNotFound
        }
        let record = accounts[index]
        guard hashPassword(password, salt: record.salt) == record.passwordHash else {
            throw AuthError.wrongPassword
        }

        var updatedUser = record.user
        updatedUser.lastLoginAt = Date()
        accounts[index] = LocalAccountRecord(user: updatedUser, salt: record.salt, passwordHash: record.passwordHash)
        try? saveLocalAccounts(accounts)

        let session = AuthenticationSession.authenticated(user: updatedUser)
        try saveCachedSession(session)
        return session
    }

    // MARK: - Helpers

    private func saveCachedSession(_ session: AuthenticationSession) throws {
        let data = try JSONEncoder().encode(session)
        try keychainService.save(key: sessionKey, data: data)
    }

    private func mapSupabaseUser(_ user: Supabase.User, fallbackDisplayName: String?) -> AuthUser {
        let email = user.email ?? ""
        let metaName: String? = {
            if case let .string(name)? = user.userMetadata["display_name"] {
                return name
            }
            return nil
        }()
        let resolvedName = fallbackDisplayName
            ?? metaName
            ?? (email.split(separator: "@").first.map(String.init) ?? "Người dùng NutriLens")

        return AuthUser(
            id: user.id,
            email: email,
            displayName: resolvedName,
            isEmailVerified: user.emailConfirmedAt != nil,
            isGuest: false,
            isMockAccount: false,
            createdAt: user.createdAt,
            lastLoginAt: Date()
        )
    }
}
