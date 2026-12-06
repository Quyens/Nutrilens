//
//  BiometricAuthService.swift
//  NutriLens
//
//  Handles Face ID / Touch ID / device passcode authentication via LocalAuthentication.
//

import Foundation
import LocalAuthentication

public enum BiometricAuthService {
    /// Authenticates the user with biometrics or device passcode fallback.
    public static func authenticate(reason: String = "Mở khóa ứng dụng NutriLens") async -> Bool {
        let context = LAContext()
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            return false
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}
