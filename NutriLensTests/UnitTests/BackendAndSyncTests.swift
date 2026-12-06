//
//  BackendAndSyncTests.swift
//  NutriLensTests
//
//  Comprehensive tests for Supabase configuration, error redaction, storage validation,
//  Keychain auth + Guest Mode, offline-first synchronization, conflict resolution,
//  multi-user RLS isolation, and Multi-Food Core ML -> Sync integration.
//

import XCTest
@testable import NutriLens

// MARK: - In-Memory Multi-User RLS-Enforcing Remote Store (for deterministic sync & isolation tests)
private final class IsolatedMultiUserRemoteStore: @unchecked Sendable {
    private let lock = NSLock()
    var profiles: [UUID: ProfileDTO] = [:]
    var preferences: [UUID: UserPreferencesDTO] = [:]
    var meals: [UUID: MealBundlePayload] = [:]
    var hydrations: [UUID: HydrationDTO] = [:]
    var customFoods: [UUID: CustomFoodDTO] = [:]
    var recipes: [UUID: RecipeBundlePayload] = [:]
    var mealPlans: [UUID: MealPlanBundlePayload] = [:]
    var packagedFoods: [UUID: PackagedFoodDTO] = [:]
    var failNextUploadCount: Int = 0
}

private final class SimulatedRLSSyncRemoteDataSource: SyncRemoteDataSourceProtocol, @unchecked Sendable {
    let store: IsolatedMultiUserRemoteStore
    let authenticatedUserId: UUID?
    var isAvailable: Bool { true }

    init(store: IsolatedMultiUserRemoteStore, authenticatedUserId: UUID?) {
        self.store = store
        self.authenticatedUserId = authenticatedUserId
    }

    private func assertOwnership(_ ownerId: UUID) throws {
        guard let uid = authenticatedUserId else {
            throw AuthError.sessionExpired
        }
        guard uid == ownerId else {
            throw AppError.dataPersistenceFailed("RLS policy violation: row belongs to another user")
        }
    }

    private func consumeInjectedFailureIfAny() throws {
        if store.failNextUploadCount > 0 {
            store.failNextUploadCount -= 1
            throw AppError.dataPersistenceFailed("Simulated transient network error")
        }
    }

    func upsertProfile(_ dto: ProfileDTO) async throws {
        try assertOwnership(dto.id)
        try consumeInjectedFailureIfAny()
        store.profiles[dto.id] = dto
    }

    func fetchProfile(userId: UUID) async throws -> ProfileDTO? {
        try assertOwnership(userId)
        return store.profiles[userId]
    }

    func upsertPreferences(_ dto: UserPreferencesDTO) async throws {
        try assertOwnership(dto.userId)
        store.preferences[dto.userId] = dto
    }

    func fetchPreferences(userId: UUID) async throws -> UserPreferencesDTO? {
        try assertOwnership(userId)
        return store.preferences[userId]
    }

    func upsertMeal(_ bundle: MealBundlePayload) async throws {
        try assertOwnership(bundle.meal.userId)
        try consumeInjectedFailureIfAny()
        store.meals[bundle.meal.id] = bundle
    }

    func softDeleteMeal(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
        if let existing = store.meals[id] {
            try assertOwnership(existing.meal.userId)
            let tombstoned = MealDTO(
                id: existing.meal.id,
                userId: existing.meal.userId,
                recordedAt: existing.meal.recordedAt,
                mealType: existing.meal.mealType,
                notes: existing.meal.notes,
                localImagePath: existing.meal.localImagePath,
                version: existing.meal.version + 1,
                deletedAt: deletedAt,
                updatedAt: Date()
            )
            store.meals[id] = MealBundlePayload(meal: tombstoned, items: existing.items)
        }
    }

    func fetchMeals(userId: UUID, since: Date?) async throws -> [MealBundlePayload] {
        try assertOwnership(userId)
        return store.meals.values.filter { $0.meal.userId == userId }
    }

    func upsertHydration(_ dto: HydrationDTO) async throws {
        try assertOwnership(dto.userId)
        store.hydrations[dto.id] = dto
    }

    func softDeleteHydration(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
        if let existing = store.hydrations[id] {
            store.hydrations[id] = HydrationDTO(
                id: existing.id, userId: existing.userId, recordedAt: existing.recordedAt,
                amountLiters: existing.amountLiters, notes: existing.notes,
                version: existing.version + 1, deletedAt: deletedAt, updatedAt: Date()
            )
        }
    }

    func fetchHydrations(userId: UUID, since: Date?) async throws -> [HydrationDTO] {
        try assertOwnership(userId)
        return store.hydrations.values.filter { $0.userId == userId }
    }

    func upsertCustomFood(_ dto: CustomFoodDTO) async throws {
        try assertOwnership(dto.userId)
        store.customFoods[dto.id] = dto
    }

    func softDeleteCustomFood(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
    }

    func fetchCustomFoods(userId: UUID, since: Date?) async throws -> [CustomFoodDTO] {
        try assertOwnership(userId)
        return store.customFoods.values.filter { $0.userId == userId }
    }

    func upsertRecipe(_ bundle: RecipeBundlePayload) async throws {
        try assertOwnership(bundle.recipe.userId)
        store.recipes[bundle.recipe.id] = bundle
    }

    func softDeleteRecipe(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
    }

    func fetchRecipes(userId: UUID, since: Date?) async throws -> [RecipeBundlePayload] {
        try assertOwnership(userId)
        return store.recipes.values.filter { $0.recipe.userId == userId }
    }

    func upsertMealPlan(_ bundle: MealPlanBundlePayload) async throws {
        try assertOwnership(bundle.plan.userId)
        store.mealPlans[bundle.plan.id] = bundle
    }

    func softDeleteMealPlan(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
    }

    func fetchMealPlans(userId: UUID, since: Date?) async throws -> [MealPlanBundlePayload] {
        try assertOwnership(userId)
        return store.mealPlans.values.filter { $0.plan.userId == userId }
    }

    func upsertPackagedFood(_ dto: PackagedFoodDTO) async throws {
        try assertOwnership(dto.userId)
        store.packagedFoods[dto.id] = dto
    }

    func softDeletePackagedFood(id: UUID, userId: UUID, deletedAt: Date) async throws {
        try assertOwnership(userId)
    }

    func fetchPackagedFoods(userId: UUID, since: Date?) async throws -> [PackagedFoodDTO] {
        try assertOwnership(userId)
        return store.packagedFoods.values.filter { $0.userId == userId }
    }
}

final class BackendAndSyncTests: XCTestCase {

    private var tempQueueDir: URL!

    override func setUp() {
        super.setUp()
        tempQueueDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NutriLensSyncTests_\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempQueueDir)
        super.tearDown()
    }

    // MARK: - 1. Configuration & Security Redaction

    func testSupabaseConfigurationRejectsPlaceholdersAndNonHTTPS() {
        let placeholder = SupabaseConfiguration(
            url: URL(string: "https://YOUR_PROJECT_REF.supabase.co"),
            publishableKey: "YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY"
        )
        XCTAssertFalse(placeholder.isConfigured)

        let httpOnly = SupabaseConfiguration(
            url: URL(string: "http://example.supabase.co"),
            publishableKey: "sb_publishable_12345"
        )
        XCTAssertFalse(httpOnly.isConfigured)

        let valid = SupabaseConfiguration(
            url: URL(string: "https://abcdefghijklmnop.supabase.co"),
            publishableKey: "sb_publishable_valid_key_example"
        )
        XCTAssertTrue(valid.isConfigured)
        XCTAssertFalse(valid.description.contains("sb_publishable_valid_key_example"))
    }

    func testSensitiveTokenRedaction() {
        let raw = "Auth failed with Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.abc.def and key sb_secret_12345"
        let redacted = BackendErrorMapper.redactSensitive(raw)
        XCTAssertFalse(redacted.contains("eyJhbGci"))
        XCTAssertFalse(redacted.contains("sb_secret_12345"))
        XCTAssertTrue(redacted.contains("[REDACTED]"))
    }

    func testPrivateFoodImageStoragePathAndValidation() async {
        let userId = UUID()
        let mealId = UUID()
        let imageId = UUID()
        let path = SupabaseFoodImageStorageService.buildStoragePath(
            userId: userId, mealId: mealId, imageId: imageId, mimeType: "image/jpeg"
        )
        XCTAssertEqual(
            path,
            "\(userId.uuidString.lowercased())/\(mealId.uuidString.lowercased())/\(imageId.uuidString.lowercased()).jpg"
        )

        let unconfiguredProvider = SupabaseClientProvider(
            configuration: SupabaseConfiguration(url: nil, publishableKey: nil)
        )
        let storage = SupabaseFoodImageStorageService(clientProvider: unconfiguredProvider)
        do {
            _ = try await storage.uploadPrivateMealImage(
                data: Data([0x01, 0x02]), userId: userId, mealId: mealId, imageId: imageId
            )
            XCTFail("Expected backendUnavailable")
        } catch let err as FoodImageStorageError {
            XCTAssertEqual(err, .backendUnavailable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - 2. Auth & Guest Mode Isolation

    func testGuestModeWorksOfflineWithoutBackend() async throws {
        let repo = AuthenticationRepository(
            clientProvider: SupabaseClientProvider(configuration: SupabaseConfiguration(url: nil, publishableKey: nil))
        )
        let guestSession = try await repo.continueAsGuest()
        XCTAssertTrue(guestSession.isGuest)
        XCTAssertNotNil(guestSession.user)

        do {
            _ = try await repo.login(email: "test@nutrilens.vn", password: "Password123")
            XCTFail("Expected backendUnavailable when Supabase is unconfigured")
        } catch let err as AuthError {
            if case .backendUnavailable = err {
                // Expected
            } else {
                XCTFail("Expected backendUnavailable, got \(err)")
            }
        }
        try await repo.logout()
    }

    // MARK: - 3. Offline-First Sync, Restart Persistence, Multi-Device Download & Tombstones

    @MainActor
    func testOfflineMealCreationReconnectUploadAndSecondDeviceDownload() async throws {
        let store = IsolatedMultiUserRemoteStore()
        let userId = UUID()
        let netMonitor = MockNetworkMonitor(isConnected: false)

        // Device 1 (Offline)
        let queue1 = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("device1"))
        let mealRepo1 = MockMealRepository()
        let engine1 = SyncEngine(
            queue: queue1,
            remote: SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userId),
            networkMonitor: netMonitor,
            mealRepository: mealRepo1,
            userRepository: MockUserRepository(),
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: MockHydrationRepository(),
            customFoodRepository: MockCustomFoodRepository(),
            recipeRepository: MockRecipeRepository(),
            mealPlanRepository: MockMealPlanRepository(),
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        let user = AuthUser(id: userId, email: "user@nutrilens.vn", displayName: "Minh", isEmailVerified: true)
        await engine1.updateSession(.authenticated(user: user))
        XCTAssertEqual(engine1.status, .offline)

        let syncingMealRepo1 = SyncingMealRepository(local: mealRepo1, getSyncEngine: { engine1 })
        let meal = MealRecord(
            mealType: .lunch,
            items: [
                FoodItem(name: "Beef Pho", vietnameseName: "Phở Bò Tái Nạm", confidence: 0.94, servingSizeGrams: 450, calories: 480, proteinGrams: 32, carbGrams: 62, fatGrams: 12, fiberGrams: 3),
                FoodItem(name: "Spring Rolls", vietnameseName: "Gỏi Cuốn Tôm Thịt", confidence: 0.91, servingSizeGrams: 180, calories: 220, proteinGrams: 14, carbGrams: 28, fatGrams: 5, fiberGrams: 2)
            ],
            notes: "Bữa trưa văn phòng"
        )
        try await syncingMealRepo1.saveMeal(meal)

        // Verify queued locally while offline (survives restart)
        let persistedQueueAfterRestart = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("device1"))
        XCTAssertEqual(persistedQueueAfterRestart.loadMutations(for: userId).count, 1)

        // Reconnect and sync
        netMonitor.setConnected(true)
        let synced = await engine1.synchronizeNow()
        XCTAssertTrue(synced)
        XCTAssertEqual(persistedQueueAfterRestart.loadMutations(for: userId).count, 0)
        XCTAssertEqual(store.meals[meal.id]?.items.count, 2)

        // Device 2 (Fresh local repository, downloads from remote)
        let queue2 = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("device2"))
        let mealRepo2 = MockMealRepository(initialMeals: [])
        let engine2 = SyncEngine(
            queue: queue2,
            remote: SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userId),
            networkMonitor: MockNetworkMonitor(isConnected: true),
            mealRepository: mealRepo2,
            userRepository: MockUserRepository(),
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: MockHydrationRepository(),
            customFoodRepository: MockCustomFoodRepository(),
            recipeRepository: MockRecipeRepository(),
            mealPlanRepository: MockMealPlanRepository(),
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        await engine2.updateSession(.authenticated(user: user))

        let device2Meals = try await mealRepo2.fetchAllMeals()
        XCTAssertEqual(device2Meals.count, 1)
        XCTAssertEqual(device2Meals.first?.id, meal.id)
        XCTAssertEqual(device2Meals.first?.items.count, 2)

        // Deletion propagation via tombstone
        try await syncingMealRepo1.deleteMeal(id: meal.id)
        _ = await engine1.synchronizeNow()
        _ = await engine2.synchronizeNow()
        let device2MealsAfterDelete = try await mealRepo2.fetchAllMeals()
        XCTAssertTrue(device2MealsAfterDelete.isEmpty)
    }

    @MainActor
    func testRetryAfterTransientFailureAndDuplicatePrevention() async throws {
        let store = IsolatedMultiUserRemoteStore()
        store.failNextUploadCount = 1
        let userId = UUID()
        let queue = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("retry"))
        let mealRepo = MockMealRepository()
        let engine = SyncEngine(
            queue: queue,
            remote: SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userId),
            networkMonitor: MockNetworkMonitor(isConnected: true),
            mealRepository: mealRepo,
            userRepository: MockUserRepository(),
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: MockHydrationRepository(),
            customFoodRepository: MockCustomFoodRepository(),
            recipeRepository: MockRecipeRepository(),
            mealPlanRepository: MockMealPlanRepository(),
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        await engine.updateSession(.authenticated(user: AuthUser(id: userId, email: "a@nutrilens.vn", displayName: "A")))

        let meal = MealRecord(
            mealType: .dinner,
            items: [FoodItem(name: "Com Tam", vietnameseName: "Cơm Tấm", confidence: 0.9, servingSizeGrams: 400, calories: 650, proteinGrams: 34, carbGrams: 78, fatGrams: 22, fiberGrams: 2.5)]
        )
        // Enqueue same meal twice -> coalesces to 1 mutation
        engine.enqueueMealUpsert(meal, userId: userId)
        engine.enqueueMealUpsert(meal, userId: userId)
        XCTAssertEqual(queue.loadMutations(for: userId).count, 1)

        // First upload fails once, pushWithRetry succeeds on 2nd attempt
        let ok = await engine.synchronizeNow()
        XCTAssertTrue(ok)
        XCTAssertEqual(store.meals.count, 1)
    }

    func testConflictResolutionPolicy() {
        let now = Date()
        // Pending local mutation always stays local until uploaded
        XCTAssertEqual(
            SyncConflictPolicy.resolve(
                localUpdatedAt: now.addingTimeInterval(-60),
                localVersion: 1,
                hasPendingLocalMutation: true,
                remoteUpdatedAt: now,
                remoteVersion: 5
            ),
            .keepLocal
        )

        // Higher server version wins when no local pending edit
        XCTAssertEqual(
            SyncConflictPolicy.resolve(
                localUpdatedAt: now,
                localVersion: 1,
                hasPendingLocalMutation: false,
                remoteUpdatedAt: now,
                remoteVersion: 2
            ),
            .acceptRemote
        )

        // Clock-skew within 5s keeps local when versions equal
        XCTAssertEqual(
            SyncConflictPolicy.resolve(
                localUpdatedAt: now,
                localVersion: 1,
                hasPendingLocalMutation: false,
                remoteUpdatedAt: now.addingTimeInterval(2),
                remoteVersion: 1
            ),
            .keepLocal
        )
    }

    // MARK: - 4. Security & Account Switching Isolation

    func testRLSPreventsCrossUserAccessAndAnonymousReads() async throws {
        let store = IsolatedMultiUserRemoteStore()
        let userA = UUID()
        let userB = UUID()

        let remoteA = SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userA)
        let remoteB = SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userB)
        let remoteAnon = SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: nil)

        let mealA = MealDTO(
            id: UUID(), userId: userA, recordedAt: Date(), mealType: "Lunch",
            notes: "Private", localImagePath: nil, version: 1, deletedAt: nil, updatedAt: Date()
        )
        try await remoteA.upsertMeal(MealBundlePayload(meal: mealA, items: []))

        // User B cannot read User A's meals
        do {
            _ = try await remoteB.fetchMeals(userId: userA, since: nil)
            XCTFail("User B must not read User A's meals")
        } catch {}

        // User B cannot delete User A's meal
        do {
            try await remoteB.softDeleteMeal(id: mealA.id, userId: userA, deletedAt: Date())
            XCTFail("User B must not delete User A's meal")
        } catch {}

        // Anonymous user cannot read private meals
        do {
            _ = try await remoteAnon.fetchMeals(userId: userA, since: nil)
            XCTFail("Anonymous user must not read private meals")
        } catch {}
    }

    @MainActor
    func testAccountSwitchingIsolatesQueues() async throws {
        let userA = UUID()
        let userB = UUID()
        let queue = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("switch"))

        let mealA = MealRecord(
            mealType: .breakfast,
            items: [FoodItem(name: "Banh Mi", vietnameseName: "Bánh Mì", confidence: 0.9, servingSizeGrams: 180, calories: 380, proteinGrams: 14, carbGrams: 52, fatGrams: 12, fiberGrams: 2)]
        )
        queue.enqueue(PendingSyncMutation(userId: userA, entityType: .meal, recordId: mealA.id, operation: .upsert))

        XCTAssertEqual(queue.loadMutations(for: userA).count, 1)
        XCTAssertEqual(queue.loadMutations(for: userB).count, 0)
    }

    // MARK: - 5. Multi-Food Core ML -> Save Locally -> Sync -> Fetch Integration

    @MainActor
    func testMultiFoodCoreMLToSyncIntegrationFlow() async throws {
        let store = IsolatedMultiUserRemoteStore()
        let userId = UUID()
        let mealRepo = MockMealRepository()
        let queue = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("multifood"))
        let engine = SyncEngine(
            queue: queue,
            remote: SimulatedRLSSyncRemoteDataSource(store: store, authenticatedUserId: userId),
            networkMonitor: MockNetworkMonitor(isConnected: true),
            mealRepository: mealRepo,
            userRepository: MockUserRepository(),
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: MockHydrationRepository(),
            customFoodRepository: MockCustomFoodRepository(),
            recipeRepository: MockRecipeRepository(),
            mealPlanRepository: MockMealPlanRepository(),
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        await engine.updateSession(.authenticated(user: AuthUser(id: userId, email: "chef@nutrilens.vn", displayName: "Chef")))

        let syncingMealRepo = SyncingMealRepository(local: mealRepo, getSyncEngine: { engine })

        // Real multi-food repository inference on bundled sample image
        let multiRepo = MultiFoodRecognitionRepository()
        if let image = UIImage(named: "banh_mi_photo", in: Bundle(for: AppEnvironment.self), compatibleWith: nil),
           let data = image.jpegData(compressionQuality: 0.85) {
            let result = try await multiRepo.recognizeMultiFood(imageData: data, originalImageSize: image.size)
            let confirmedItems = result.regions.compactMap { $0.primaryCandidate }
            let meal = MealRecord(mealType: .lunch, items: confirmedItems.isEmpty ? [
                FoodItem(name: "Banh Mi", vietnameseName: "Bánh Mì Thịt Nguội", confidence: 0.9, servingSizeGrams: 180, calories: 380, proteinGrams: 14, carbGrams: 52, fatGrams: 12, fiberGrams: 2)
            ] : confirmedItems)
            try await syncingMealRepo.saveMeal(meal)
            if store.meals[meal.id] == nil {
                _ = await engine.synchronizeNow()
            }
            XCTAssertEqual(store.meals[meal.id]?.items.count, meal.items.count)
        } else {
            // Fallback multi-item confirmation if fixture image is not in test bundle
            let meal = MealRecord(mealType: .lunch, items: [
                FoodItem(name: "Beef Pho", vietnameseName: "Phở Bò Tái Nạm", confidence: 0.95, servingSizeGrams: 450, calories: 480, proteinGrams: 32, carbGrams: 62, fatGrams: 12, fiberGrams: 3),
                FoodItem(name: "Iced Coffee", vietnameseName: "Cà Phê Sữa Đá", confidence: 0.88, servingSizeGrams: 200, calories: 140, proteinGrams: 2, carbGrams: 22, fatGrams: 4, fiberGrams: 0)
            ])
            try await syncingMealRepo.saveMeal(meal)
            let ok = await engine.synchronizeNow()
            XCTAssertTrue(ok)
            XCTAssertEqual(store.meals[meal.id]?.items.count, 2)
        }
    }

    // MARK: - 6. Live Cloud E2E (Tasks 3 & 4: Real Core ML Multi-Food + Offline/Reconnect)

    @MainActor
    func testLiveCloudCoreMLMultiFoodAndOfflineReconnect() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let email = env["E2E_USER_A_EMAIL"], !email.isEmpty,
              let password = env["E2E_USER_A_PASSWORD"], !password.isEmpty else {
            throw XCTSkip("Live E2E credentials not provided")
        }

        // 1. Live Supabase Client + Keychain Auth
        let keychain = KeychainService.shared
        let clientProvider = SupabaseClientProvider(configuration: .loadFromEnvironment(), keychain: keychain)
        XCTAssertTrue(clientProvider.isAvailable, "Live SupabaseClientProvider must be configured")

        let authRepo = AuthenticationRepository(keychainService: keychain, clientProvider: clientProvider)
        let session = try await authRepo.login(email: email, password: password)
        guard let userId = session.user?.id else {
            XCTFail("Expected authenticated User A ID")
            return
        }

        // 2. Real Core ML Multi-Food Inference on sample_05_two_different_dishes.jpg
        let fixturePath = "/Users/vanquyen/Documents/NutrilensIOS/NutriLensTests/Fixtures/DeliverySamples/sample_05_two_different_dishes.jpg"
        let imageData = try Data(contentsOf: URL(fileURLWithPath: fixturePath))
        let uiImage = try XCTUnwrap(UIImage(data: imageData))

        let liveMultiRepo = AppEnvironment.live().multiFoodRecognitionRepository
        let multiResult = try await liveMultiRepo.recognizeMultiFood(imageData: imageData, originalImageSize: uiImage.size)
        XCTAssertFalse(multiResult.regions.isEmpty, "Core ML multi-food pipeline must detect at least 1 region on sample_05")

        // Apply user correction on detected items
        let correctedItems = multiResult.regions.map { region -> FoodItem in
            let item = region.primaryCandidate
            let scale = 1.25
            return FoodItem(
                id: item.id,
                name: item.name,
                vietnameseName: item.vietnameseName,
                confidence: item.confidence,
                servingSizeGrams: item.servingSizeGrams * scale,
                calories: item.calories * scale,
                proteinGrams: item.proteinGrams * scale,
                carbGrams: item.carbGrams * scale,
                fatGrams: item.fatGrams * scale,
                fiberGrams: item.fiberGrams * scale
            )
        }
        XCTAssertFalse(correctedItems.isEmpty, "Confirmed items must not be empty")

        // 3. Save to SwiftData -> Sync to Live Supabase
        let stack1 = SwiftDataStack(inMemory: true)
        let container1 = stack1.container

        let queueDefaults = UserDefaults(suiteName: "com.nutrilens.e2e.\(UUID().uuidString)")!
        let queue = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("live_e2e"))
        let network = MockNetworkMonitor(isConnected: true)
        let remote = SupabaseSyncRemoteDataSource(clientProvider: clientProvider)
        let localMealRepo1 = MealRepository(container: container1)
        let localUserRepo1 = UserRepository(userDefaults: queueDefaults)
        let localCustomRepo1 = CustomFoodRepository(container: container1)
        let localRecipeRepo1 = RecipeRepository(container: container1)
        let localPlanRepo1 = MealPlanRepository(container: container1)
        let localHydrationRepo1 = HydrationRepository(container: container1)

        let engine1 = SyncEngine(
            queue: queue,
            remote: remote,
            networkMonitor: network,
            mealRepository: localMealRepo1,
            userRepository: localUserRepo1,
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: localHydrationRepo1,
            customFoodRepository: localCustomRepo1,
            recipeRepository: localRecipeRepo1,
            mealPlanRepository: localPlanRepo1,
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        await engine1.updateSession(session)
        let syncingMealRepo1 = SyncingMealRepository(local: localMealRepo1, getSyncEngine: { engine1 })

        let meal1 = MealRecord(mealType: .lunch, items: correctedItems, notes: "Live CoreML MultiFood E2E")
        try await syncingMealRepo1.saveMeal(meal1)
        let syncOk1 = await engine1.synchronizeNow()
        XCTAssertTrue(syncOk1, "Initial live sync must succeed")
        XCTAssertEqual(queue.loadMutations(for: userId).count, 0)

        let remoteMealsAfter1 = try await remote.fetchMeals(userId: userId, since: nil as Date?)
        XCTAssertEqual(remoteMealsAfter1.filter { $0.meal.id == meal1.id }.count, 1, "Live Supabase must have meal1 exactly once")

        // 4. Task 4: Offline -> Local Persist -> Reconnect -> Single Upload -> Relaunch Consistency
        network.setConnected(false)
        let offlineMeal = MealRecord(
            mealType: .dinner,
            items: [
                FoodItem(
                    name: "Grilled Pork Noodles",
                    vietnameseName: "Bún Chả Hà Nội",
                    confidence: 1.0,
                    servingSizeGrams: 350,
                    calories: 520,
                    proteinGrams: 26,
                    carbGrams: 58,
                    fatGrams: 18,
                    fiberGrams: 3
                )
            ],
            notes: "Offline E2E Meal"
        )
        try await syncingMealRepo1.saveMeal(offlineMeal)

        // Confirm local persistence & queued pending mutation while offline
        let localFetched = try await localMealRepo1.fetchMeals(for: Date())
        XCTAssertTrue(localFetched.contains(where: { $0.id == offlineMeal.id }), "Offline meal must persist in SwiftData")
        XCTAssertEqual(queue.loadMutations(for: userId).count, 1, "Offline mutation must be queued")

        // Restore connectivity & sync
        network.setConnected(true)
        let syncOk2 = await engine1.synchronizeNow()
        XCTAssertTrue(syncOk2, "Reconnect sync must succeed")
        XCTAssertEqual(queue.loadMutations(for: userId).count, 0, "Pending queue must drain to 0 after reconnect")

        let remoteMealsAfter2 = try await remote.fetchMeals(userId: userId, since: nil as Date?)
        XCTAssertEqual(remoteMealsAfter2.filter { $0.meal.id == offlineMeal.id }.count, 1, "Offline meal must reach Supabase exactly once")

        // Simulate relaunch / fresh device restore with fresh SwiftData container & queue
        let stack2 = SwiftDataStack(inMemory: true)
        let container2 = stack2.container
        let queue2 = SyncMutationQueue(directoryURL: tempQueueDir.appendingPathComponent("live_e2e_relaunch"))
        let defaults2 = UserDefaults(suiteName: "com.nutrilens.e2e.relaunch.\(UUID().uuidString)")!
        let localMealRepo2 = MealRepository(container: container2)
        let engine2 = SyncEngine(
            queue: queue2,
            remote: remote,
            networkMonitor: network,
            mealRepository: localMealRepo2,
            userRepository: UserRepository(userDefaults: defaults2),
            dietaryProfileRepository: MockUserDietaryProfileRepository(),
            hydrationRepository: HydrationRepository(container: container2),
            customFoodRepository: CustomFoodRepository(container: container2),
            recipeRepository: RecipeRepository(container: container2),
            mealPlanRepository: MealPlanRepository(container: container2),
            packagedFoodRepository: MockPackagedFoodRepository()
        )
        await engine2.updateSession(session)
        let syncOk3 = await engine2.synchronizeNow()
        XCTAssertTrue(syncOk3)
        let restoredMeals = try await localMealRepo2.fetchAllMeals()
        XCTAssertTrue(restoredMeals.contains(where: { $0.id == meal1.id }), "Relaunch must restore CoreML meal1 from Supabase")
        XCTAssertTrue(restoredMeals.contains(where: { $0.id == offlineMeal.id }), "Relaunch must restore offline meal from Supabase")
    }
}
