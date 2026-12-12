//
//  NutriLensApp.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App.
//

import SwiftUI
import SwiftData

@main
struct NutriLensApp: App {
    @StateObject private var environment: AppEnvironment
    @State private var isOnboardingCompleted: Bool = true
    @AppStorage("nutrilens_biometrics_lock") private var isBiometricsLockEnabled: Bool = false
    @State private var isUnlocked: Bool = false
    private let swiftDataStack = SwiftDataStack.shared
    private let isTestEnvironment: Bool

    init() {
        NotificationReminderService.configureForegroundDelegate()
        // Detect if running under XCTest (unless live E2E explicitly requested)
        let env = ProcessInfo.processInfo.environment
        let isRunningTests = env["XCTestConfigurationFilePath"] != nil
        self.isTestEnvironment = isRunningTests
        let forceLiveE2E = env["NUTRILENS_E2E_LIVE"] == "1"
        if isRunningTests && !forceLiveE2E {
            _environment = StateObject(wrappedValue: AppEnvironment.mock())
        } else {
            _environment = StateObject(wrappedValue: AppEnvironment.live())
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if isOnboardingCompleted {
                    MainTabView()
                        .environmentObject(environment)
                } else {
                    OnboardingView(
                        viewModel: OnboardingViewModel(
                            userRepository: environment.userRepository,
                            onComplete: {
                                isOnboardingCompleted = true
                            }
                        )
                    )
                    .environmentObject(environment)
                }
            }
            .task {
                if let profile = try? await environment.userRepository.getUserProfile() {
                    isOnboardingCompleted = profile.isOnboardingCompleted
                }
            }
            .onOpenURL { url in
                if url.scheme == "nutrilens", url.host == "scan" {
                    NotificationCenter.default.post(name: Notification.Name("nutrilens.openScanTab"), object: nil)
                    return
                }
                guard let client = environment.supabaseClientProvider.client else { return }
                client.auth.handle(url)
            }
            .overlay {
                if isBiometricsLockEnabled && !isUnlocked && !isTestEnvironment {
                    ZStack {
                        Color(.systemBackground).ignoresSafeArea()
                        VStack(spacing: 16) {
                            Image(systemName: "faceid")
                                .font(.system(size: 52))
                                .foregroundColor(AppColors.primary)
                            Text("NutriLens đã được khóa")
                                .font(AppTypography.title2)
                            Button("Mở khóa với Face ID") {
                                Task {
                                    isUnlocked = await BiometricAuthService.authenticate()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppColors.primary)
                        }
                    }
                    .task {
                        isUnlocked = await BiometricAuthService.authenticate()
                    }
                }
            }
        }
        .modelContainer(swiftDataStack.container)
    }
}
