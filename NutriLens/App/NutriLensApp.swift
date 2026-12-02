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
    private let swiftDataStack = SwiftDataStack.shared

    init() {
        // Detect if running under XCTest (unless live E2E explicitly requested)
        let env = ProcessInfo.processInfo.environment
        let isRunningTests = env["XCTestConfigurationFilePath"] != nil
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
                guard let client = environment.supabaseClientProvider.client else { return }
                client.auth.handle(url)
            }
        }
        .modelContainer(swiftDataStack.container)
    }
}
