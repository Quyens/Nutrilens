//
//  SyncEngine.swift
//  NutriLens
//
//  Offline-first synchronization engine coordinating local SwiftData repositories,
//  persistent per-user mutation queue, conflict resolution, and Supabase remote sync.
//

import Foundation
import Combine

@MainActor
public final class SyncEngine: ObservableObject {
    @Published public private(set) var status: SyncStatus = .signedOut
    @Published public private(set) var pendingMutationCount: Int = 0
    @Published public private(set) var activeUserId: UUID?

    private let queue: SyncMutationQueue
    private let remote: SyncRemoteDataSourceProtocol
    private let networkMonitor: NetworkMonitorProtocol

    private let mealRepository: MealRepositoryProtocol
    private let userRepository: UserRepositoryProtocol
    private let dietaryProfileRepository: UserDietaryProfileRepositoryProtocol
    private let hydrationRepository: HydrationRepositoryProtocol
    private let customFoodRepository: CustomFoodRepositoryProtocol
    private let recipeRepository: RecipeRepositoryProtocol
    private let mealPlanRepository: MealPlanRepositoryProtocol
    private let packagedFoodRepository: PackagedFoodRepositoryProtocol

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var isSyncInFlight = false
    private var monitorTask: Task<Void, Never>?

    public static let maxRetryAttempts = 4

    public init(
        queue: SyncMutationQueue = SyncMutationQueue(),
        remote: SyncRemoteDataSourceProtocol,
        networkMonitor: NetworkMonitorProtocol = NetworkMonitorService.shared,
        mealRepository: MealRepositoryProtocol,
        userRepository: UserRepositoryProtocol,
        dietaryProfileRepository: UserDietaryProfileRepositoryProtocol,
        hydrationRepository: HydrationRepositoryProtocol,
        customFoodRepository: CustomFoodRepositoryProtocol,
        recipeRepository: RecipeRepositoryProtocol,
        mealPlanRepository: MealPlanRepositoryProtocol,
        packagedFoodRepository: PackagedFoodRepositoryProtocol
    ) {
        self.queue = queue
        self.remote = remote
        self.networkMonitor = networkMonitor
        self.mealRepository = mealRepository
        self.userRepository = userRepository
        self.dietaryProfileRepository = dietaryProfileRepository
        self.hydrationRepository = hydrationRepository
        self.customFoodRepository = customFoodRepository
        self.recipeRepository = recipeRepository
        self.mealPlanRepository = mealPlanRepository
        self.packagedFoodRepository = packagedFoodRepository

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        startNetworkObservation()
    }

    deinit {
        monitorTask?.cancel()
    }

    private func startNetworkObservation() {
        monitorTask = Task { [weak self] in
            guard let self else { return }
            for await connected in networkMonitor.statusStream() {
                if Task.isCancelled { break }
                if !connected {
                    if self.activeUserId != nil {
                        self.status = .offline
                    }
                } else if self.activeUserId != nil {
                    await self.synchronizeNow()
                }
            }
        }
    }

    // MARK: - Session & Account Isolation

    public func updateSession(_ session: AuthenticationSession) async {
        guard session.isAuthenticated, !session.isGuest, let user = session.user else {
            activeUserId = nil
            pendingMutationCount = 0
            status = .signedOut
            return
        }

        let previousUserId = activeUserId
        if let previousUserId, previousUserId != user.id {
            AppLogger.security.info("Account switched; isolating sync state for new user.")
        }

        activeUserId = user.id
        refreshPendingCount()

        if !networkMonitor.isConnected {
            status = .offline
        } else {
            await synchronizeNow()
        }
    }

    public func refreshPendingCount() {
        guard let userId = activeUserId else {
            pendingMutationCount = 0
            return
        }
        pendingMutationCount = queue.loadMutations(for: userId).count
    }

    // MARK: - Explicit Guest -> Account Migration

    /// Explicitly migrates local guest records into the authenticated user's cloud sync queue.
    /// Never called automatically without user confirmation.
    public func migrateLocalDataToAuthenticatedAccount(userId: UUID) async {
        activeUserId = userId

        if let profile = try? await userRepository.getUserProfile() {
            enqueueProfileUpsert(profile, userId: userId, email: nil)
        }
        if let dietary = try? await dietaryProfileRepository.getDietaryProfile() {
            enqueueDietaryProfileUpsert(dietary, userId: userId)
        }
        if let meals = try? await mealRepository.fetchAllMeals() {
            for meal in meals {
                enqueueMealUpsert(meal, userId: userId)
            }
        }
        if let hydrations = try? await hydrationRepository.fetchHydration(from: Date.distantPast, to: Date.distantFuture) {
            for h in hydrations {
                enqueueHydrationUpsert(h, userId: userId)
            }
        }
        if let foods = try? await customFoodRepository.fetchAllCustomFoods() {
            for f in foods {
                enqueueCustomFoodUpsert(f, userId: userId)
            }
        }
        if let recipes = try? await recipeRepository.fetchAllRecipes() {
            for r in recipes {
                enqueueRecipeUpsert(r, userId: userId)
            }
        }
        if let packaged = try? await packagedFoodRepository.fetchAll() {
            for p in packaged {
                enqueuePackagedFoodUpsert(p, userId: userId)
            }
        }

        refreshPendingCount()
        await synchronizeNow()
    }

    // MARK: - Enqueue Helpers (Local-First)

    public func enqueueProfileUpsert(_ profile: UserProfile, userId: UUID, email: String?) {
        let dto = ProfileDTO(
            id: userId,
            email: email,
            displayName: profile.name,
            goal: profile.goal.rawValue,
            dailyCalorieTarget: profile.dailyCalorieTarget,
            dailyProteinTargetGrams: profile.dailyProteinTargetGrams,
            dailyCarbTargetGrams: profile.dailyCarbTargetGrams,
            dailyFatTargetGrams: profile.dailyFatTargetGrams,
            isOnboardingCompleted: profile.isOnboardingCompleted,
            version: 1,
            updatedAt: Date()
        )
        enqueueDTO(dto, userId: userId, entityType: .profile, recordId: userId, operation: .upsert)
    }

    public func enqueueDietaryProfileUpsert(_ dietary: UserDietaryProfile, userId: UUID) {
        let dto = UserPreferencesDTO(
            id: dietary.id,
            userId: userId,
            preferredCategories: dietary.preferredCategories,
            dislikedIngredients: dietary.dislikedIngredients,
            declaredAllergens: dietary.declaredAllergens.map { $0.rawValue },
            dietaryPreferences: dietary.dietaryPreferences.map { $0.rawValue },
            version: 1,
            updatedAt: dietary.updatedAt
        )
        enqueueDTO(dto, userId: userId, entityType: .dietaryProfile, recordId: userId, operation: .upsert)
    }

    public func enqueueMealUpsert(_ meal: MealRecord, userId: UUID) {
        let mealDTO = MealDTO(
            id: meal.id,
            userId: userId,
            recordedAt: meal.timestamp,
            mealType: meal.mealType.rawValue,
            notes: meal.notes,
            localImagePath: meal.imagePath,
            version: 1,
            deletedAt: nil,
            updatedAt: Date()
        )
        let itemDTOs = meal.items.map { item in
            MealItemDTO(
                id: item.id,
                mealId: meal.id,
                userId: userId,
                name: item.name,
                vietnameseName: item.vietnameseName,
                confidence: item.confidence,
                servingSizeGrams: item.servingSizeGrams,
                calories: item.calories,
                proteinGrams: item.proteinGrams,
                carbGrams: item.carbGrams,
                fatGrams: item.fatGrams,
                fiberGrams: item.fiberGrams
            )
        }
        let bundle = MealBundlePayload(meal: mealDTO, items: itemDTOs)
        enqueueDTO(bundle, userId: userId, entityType: .meal, recordId: meal.id, operation: .upsert)
    }

    public func enqueueMealDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .meal, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    public func enqueueHydrationUpsert(_ record: HydrationRecord, userId: UUID) {
        let dto = HydrationDTO(
            id: record.id,
            userId: userId,
            recordedAt: record.timestamp,
            amountLiters: record.amountLiters,
            notes: record.notes,
            version: 1,
            deletedAt: nil,
            updatedAt: Date()
        )
        enqueueDTO(dto, userId: userId, entityType: .hydration, recordId: record.id, operation: .upsert)
    }

    public func enqueueHydrationDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .hydration, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    public func enqueueCustomFoodUpsert(_ food: CustomFood, userId: UUID) {
        let dto = CustomFoodDTO(
            id: food.id,
            userId: userId,
            name: food.name,
            category: food.category,
            brand: food.brand,
            servingUnit: food.servingUnit,
            servingSizeGrams: food.servingSizeGrams,
            calories: food.calories,
            proteinGrams: food.proteinGrams,
            carbGrams: food.carbGrams,
            fatGrams: food.fatGrams,
            fiberGrams: food.fiberGrams,
            notes: food.notes,
            isFavorite: food.isFavorite,
            version: 1,
            deletedAt: nil,
            updatedAt: food.updatedAt
        )
        enqueueDTO(dto, userId: userId, entityType: .customFood, recordId: food.id, operation: .upsert)
    }

    public func enqueueCustomFoodDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .customFood, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    public func enqueueRecipeUpsert(_ recipe: Recipe, userId: UUID) {
        let recipeDTO = RecipeDTO(
            id: recipe.id,
            userId: userId,
            name: recipe.name,
            category: "Công thức",
            servings: recipe.servings,
            instructions: recipe.instructions.isEmpty ? nil : recipe.instructions.joined(separator: "\n"),
            notes: recipe.notes,
            isFavorite: recipe.isFavorite,
            version: 1,
            deletedAt: nil,
            updatedAt: recipe.updatedAt
        )
        let ingDTOs = recipe.ingredients.map { ing in
            let factor = 100.0 / max(ing.amountGrams, 1.0)
            return RecipeIngredientDTO(
                id: ing.id,
                recipeId: recipe.id,
                userId: userId,
                name: ing.name,
                quantity: ing.amountGrams,
                unit: ing.servingUnit,
                gramsEquivalent: ing.amountGrams,
                caloriesPer100g: ing.calories * factor,
                proteinPer100g: ing.proteinGrams * factor,
                carbPer100g: ing.carbGrams * factor,
                fatPer100g: ing.fatGrams * factor,
                fiberPer100g: ing.fiberGrams * factor
            )
        }
        enqueueDTO(RecipeBundlePayload(recipe: recipeDTO, ingredients: ingDTOs), userId: userId, entityType: .recipe, recordId: recipe.id, operation: .upsert)
    }

    public func enqueueRecipeDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .recipe, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    public func enqueueMealPlanUpsert(_ plan: PlannedMeal, userId: UUID) {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.dateFormat = "yyyy-MM-dd"
        let planDTO = MealPlanDTO(
            id: plan.id,
            userId: userId,
            plannedDate: fmt.string(from: plan.scheduledDate),
            mealType: plan.mealCategory.rawValue,
            status: plan.status.rawValue,
            notes: plan.notes,
            loggedMealId: plan.linkedDiaryRecordId,
            version: 1,
            deletedAt: nil,
            updatedAt: plan.updatedAt
        )
        let itemDTOs = plan.foodItems.map { item in
            MealPlanItemDTO(
                id: item.id,
                mealPlanId: plan.id,
                userId: userId,
                name: item.displayName,
                vietnameseName: item.displayName,
                servingSizeGrams: item.quantity,
                calories: item.nutritionSnapshot.calories,
                proteinGrams: item.nutritionSnapshot.proteinGrams,
                carbGrams: item.nutritionSnapshot.carbGrams,
                fatGrams: item.nutritionSnapshot.fatGrams,
                fiberGrams: item.nutritionSnapshot.fiberGrams,
                sourceType: item.sourceType.rawValue,
                sourceId: item.sourceId.flatMap { UUID(uuidString: $0) }
            )
        }
        enqueueDTO(MealPlanBundlePayload(plan: planDTO, items: itemDTOs), userId: userId, entityType: .mealPlan, recordId: plan.id, operation: .upsert)
    }

    public func enqueueMealPlanDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .mealPlan, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    public func enqueuePackagedFoodUpsert(_ food: PackagedFood, userId: UUID) {
        let dto = PackagedFoodDTO(
            id: food.id,
            userId: userId,
            barcode: food.barcode,
            barcodeType: food.barcodeType.rawValue,
            productName: food.productName,
            brand: food.brand,
            servingSizeGrams: food.serving.servingGramsEquivalent,
            servingUnit: food.serving.servingUnit,
            calories: food.nutrition.calories,
            proteinGrams: food.nutrition.proteinGrams,
            carbGrams: food.nutrition.carbGrams,
            fatGrams: food.nutrition.fatGrams,
            fiberGrams: food.nutrition.fiberGrams ?? 0,
            isFavorite: food.isFavorite,
            lastScannedAt: food.lastScannedAt,
            version: 1,
            deletedAt: nil,
            updatedAt: food.updatedAt
        )
        enqueueDTO(dto, userId: userId, entityType: .packagedFood, recordId: food.id, operation: .upsert)
    }

    public func enqueuePackagedFoodDelete(id: UUID, userId: UUID) {
        queue.enqueue(PendingSyncMutation(userId: userId, entityType: .packagedFood, recordId: id, operation: .delete))
        refreshPendingCount()
    }

    private func enqueueDTO<T: Encodable>(
        _ payload: T,
        userId: UUID,
        entityType: SyncEntityType,
        recordId: UUID,
        operation: SyncMutationOperation
    ) {
        let data = try? encoder.encode(payload)
        queue.enqueue(PendingSyncMutation(
            userId: userId,
            entityType: entityType,
            recordId: recordId,
            operation: operation,
            payloadJSON: data
        ))
        refreshPendingCount()
    }

    // MARK: - Full Bidirectional Sync Cycle

    @discardableResult
    public func synchronizeNow() async -> Bool {
        guard let userId = activeUserId else {
            status = .signedOut
            return false
        }
        guard networkMonitor.isConnected else {
            status = .offline
            return false
        }
        guard remote.isAvailable else {
            status = .offline
            return false
        }
        while isSyncInFlight {
            try? await Task.sleep(nanoseconds: 25_000_000)
        }

        isSyncInFlight = true
        status = .syncing
        defer { isSyncInFlight = false }

        do {
            // 1. Upload pending local mutations with bounded exponential backoff
            let mutations = queue.loadMutations(for: userId)
            for mutation in mutations {
                if mutation.retryCount >= Self.maxRetryAttempts {
                    continue
                }
                try await pushWithRetry(mutation: mutation, userId: userId)
                queue.markCompleted(mutationId: mutation.id, userId: userId)
            }

            // 2. Download remote changes incrementally & resolve conflicts
            let lastSynced = queue.loadLastSyncedAt(for: userId)
            try await pullAndReconcile(userId: userId, since: lastSynced)

            // 3. Verify & record checkpoint only after both upload & download succeed
            let now = Date()
            queue.saveLastSyncedAt(now, for: userId)
            refreshPendingCount()
            status = .synchronized(lastSyncedAt: now)
            return true
        } catch {
            refreshPendingCount()
            let msg = BackendErrorMapper.redactSensitive(error.localizedDescription)
            status = .error(msg)
            AppLogger.data.error("Sync failed: \(msg)")
            return false
        }
    }

    private func pushWithRetry(mutation: PendingSyncMutation, userId: UUID) async throws {
        var attempt = 0
        var lastError: Error?
        while attempt < 3 {
            do {
                try await pushSingleMutation(mutation, userId: userId)
                return
            } catch {
                lastError = error
                attempt += 1
                if attempt < 3 {
                    let backoffNs = UInt64(pow(2.0, Double(attempt - 1))) * 500_000_000
                    try? await Task.sleep(nanoseconds: backoffNs)
                }
            }
        }
        let err = lastError ?? AppError.dataPersistenceFailed("Sync retry exhausted")
        queue.markFailed(mutationId: mutation.id, userId: userId, errorMessage: err.localizedDescription)
        throw err
    }

    private func pushSingleMutation(_ mutation: PendingSyncMutation, userId: UUID) async throws {
        switch (mutation.entityType, mutation.operation) {
        case (.profile, .upsert):
            if let data = mutation.payloadJSON {
                let dto = try decoder.decode(ProfileDTO.self, from: data)
                try await remote.upsertProfile(dto)
            }
        case (.dietaryProfile, .upsert):
            if let data = mutation.payloadJSON {
                let dto = try decoder.decode(UserPreferencesDTO.self, from: data)
                try await remote.upsertPreferences(dto)
            }
        case (.meal, .upsert):
            if let data = mutation.payloadJSON {
                let bundle = try decoder.decode(MealBundlePayload.self, from: data)
                try await remote.upsertMeal(bundle)
            }
        case (.meal, .delete):
            try await remote.softDeleteMeal(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        case (.hydration, .upsert):
            if let data = mutation.payloadJSON {
                let dto = try decoder.decode(HydrationDTO.self, from: data)
                try await remote.upsertHydration(dto)
            }
        case (.hydration, .delete):
            try await remote.softDeleteHydration(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        case (.customFood, .upsert):
            if let data = mutation.payloadJSON {
                let dto = try decoder.decode(CustomFoodDTO.self, from: data)
                try await remote.upsertCustomFood(dto)
            }
        case (.customFood, .delete):
            try await remote.softDeleteCustomFood(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        case (.recipe, .upsert):
            if let data = mutation.payloadJSON {
                let bundle = try decoder.decode(RecipeBundlePayload.self, from: data)
                try await remote.upsertRecipe(bundle)
            }
        case (.recipe, .delete):
            try await remote.softDeleteRecipe(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        case (.mealPlan, .upsert):
            if let data = mutation.payloadJSON {
                let bundle = try decoder.decode(MealPlanBundlePayload.self, from: data)
                try await remote.upsertMealPlan(bundle)
            }
        case (.mealPlan, .delete):
            try await remote.softDeleteMealPlan(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        case (.packagedFood, .upsert):
            if let data = mutation.payloadJSON {
                let dto = try decoder.decode(PackagedFoodDTO.self, from: data)
                try await remote.upsertPackagedFood(dto)
            }
        case (.packagedFood, .delete):
            try await remote.softDeletePackagedFood(id: mutation.recordId, userId: userId, deletedAt: mutation.updatedAt)
        default:
            break
        }
    }

    private func pullAndReconcile(userId: UUID, since: Date?) async throws {
        // 1. Profile
        if let remoteProfile = try await remote.fetchProfile(userId: userId),
           !queue.hasPendingMutation(userId: userId, entityType: .profile, recordId: userId) {
            let local = try? await userRepository.getUserProfile()
            let updated = UserProfile(
                id: local?.id ?? userId,
                name: remoteProfile.displayName,
                goal: DietaryGoal(rawValue: remoteProfile.goal) ?? local?.goal ?? .balancedNutrition,
                dailyCalorieTarget: remoteProfile.dailyCalorieTarget,
                dailyProteinTargetGrams: remoteProfile.dailyProteinTargetGrams,
                dailyCarbTargetGrams: remoteProfile.dailyCarbTargetGrams,
                dailyFatTargetGrams: remoteProfile.dailyFatTargetGrams,
                isOnboardingCompleted: remoteProfile.isOnboardingCompleted
            )
            try await userRepository.saveUserProfile(updated)
        }

        // 2. Dietary Preferences
        if let remotePrefs = try await remote.fetchPreferences(userId: userId),
           !queue.hasPendingMutation(userId: userId, entityType: .dietaryProfile, recordId: userId) {
            let localPrefs = try? await dietaryProfileRepository.getDietaryProfile()
            let resolution = SyncConflictPolicy.resolve(
                localUpdatedAt: localPrefs?.updatedAt,
                localVersion: 1,
                hasPendingLocalMutation: false,
                remoteUpdatedAt: remotePrefs.updatedAt,
                remoteVersion: remotePrefs.version
            )
            if resolution == .acceptRemote {
                let allergens = Set(remotePrefs.declaredAllergens.compactMap { AllergenType(rawValue: $0) })
                let prefs = Set(remotePrefs.dietaryPreferences.compactMap { DietaryPreferenceType(rawValue: $0) })
                let updated = UserDietaryProfile(
                    id: remotePrefs.id,
                    preferredCategories: remotePrefs.preferredCategories,
                    dislikedIngredients: remotePrefs.dislikedIngredients,
                    declaredAllergens: allergens,
                    dietaryPreferences: prefs,
                    updatedAt: remotePrefs.updatedAt
                )
                try await dietaryProfileRepository.saveDietaryProfile(updated)
            }
        }

        // 3. Meals (including tombstone deletion propagation)
        let remoteMeals = try await remote.fetchMeals(userId: userId, since: since)
        for bundle in remoteMeals {
            if queue.hasPendingMutation(userId: userId, entityType: .meal, recordId: bundle.meal.id) {
                continue
            }
            if bundle.meal.deletedAt != nil {
                try? await mealRepository.deleteMeal(id: bundle.meal.id)
            } else {
                let mealType = MealType(rawValue: bundle.meal.mealType) ?? .lunch
                let items = bundle.items.map { item in
                    FoodItem(
                        id: item.id,
                        name: item.name,
                        vietnameseName: item.vietnameseName,
                        confidence: item.confidence,
                        servingSizeGrams: item.servingSizeGrams,
                        calories: item.calories,
                        proteinGrams: item.proteinGrams,
                        carbGrams: item.carbGrams,
                        fatGrams: item.fatGrams,
                        fiberGrams: item.fiberGrams
                    )
                }
                let record = MealRecord(
                    id: bundle.meal.id,
                    timestamp: bundle.meal.recordedAt,
                    mealType: mealType,
                    items: items,
                    notes: bundle.meal.notes,
                    imagePath: bundle.meal.localImagePath
                )
                try await mealRepository.updateMeal(record)
            }
        }

        // 4. Hydration
        let remoteHydrations = try await remote.fetchHydrations(userId: userId, since: since)
        for h in remoteHydrations {
            if queue.hasPendingMutation(userId: userId, entityType: .hydration, recordId: h.id) { continue }
            if h.deletedAt != nil {
                try? await hydrationRepository.deleteHydration(id: h.id)
            } else {
                try await hydrationRepository.saveHydration(HydrationRecord(
                    id: h.id,
                    timestamp: h.recordedAt,
                    amountLiters: h.amountLiters,
                    notes: h.notes
                ))
            }
        }

        // 5. Custom Foods
        let remoteFoods = try await remote.fetchCustomFoods(userId: userId, since: since)
        for f in remoteFoods {
            if queue.hasPendingMutation(userId: userId, entityType: .customFood, recordId: f.id) { continue }
            if f.deletedAt != nil {
                try? await customFoodRepository.deleteCustomFood(id: f.id)
            } else {
                try await customFoodRepository.saveCustomFood(CustomFood(
                    id: f.id,
                    name: f.name,
                    category: f.category,
                    brand: f.brand,
                    servingUnit: f.servingUnit,
                    servingSizeGrams: f.servingSizeGrams,
                    calories: f.calories,
                    proteinGrams: f.proteinGrams,
                    carbGrams: f.carbGrams,
                    fatGrams: f.fatGrams,
                    fiberGrams: f.fiberGrams,
                    notes: f.notes,
                    isFavorite: f.isFavorite,
                    updatedAt: f.updatedAt
                ))
            }
        }

        // 6. Recipes
        let remoteRecipes = try await remote.fetchRecipes(userId: userId, since: since)
        for bundle in remoteRecipes {
            if queue.hasPendingMutation(userId: userId, entityType: .recipe, recordId: bundle.recipe.id) { continue }
            if bundle.recipe.deletedAt != nil {
                try? await recipeRepository.deleteRecipe(id: bundle.recipe.id)
            } else {
                let ingredients = bundle.ingredients.map { ing in
                    let factor = ing.gramsEquivalent / 100.0
                    return RecipeIngredient(
                        id: ing.id,
                        name: ing.name,
                        amountGrams: ing.gramsEquivalent,
                        servingUnit: ing.unit,
                        calories: ing.caloriesPer100g * factor,
                        proteinGrams: ing.proteinPer100g * factor,
                        carbGrams: ing.carbPer100g * factor,
                        fatGrams: ing.fatPer100g * factor,
                        fiberGrams: ing.fiberPer100g * factor
                    )
                }
                let instructionsList = bundle.recipe.instructions?
                    .split(separator: "\n")
                    .map(String.init) ?? []
                try await recipeRepository.saveRecipe(Recipe(
                    id: bundle.recipe.id,
                    name: bundle.recipe.name,
                    servings: bundle.recipe.servings,
                    ingredients: ingredients,
                    instructions: instructionsList,
                    notes: bundle.recipe.notes,
                    isFavorite: bundle.recipe.isFavorite,
                    updatedAt: bundle.recipe.updatedAt
                ))
            }
        }

        // 7. Weekly Meal Plans
        let dateFmt = DateFormatter()
        dateFmt.calendar = Calendar(identifier: .gregorian)
        dateFmt.dateFormat = "yyyy-MM-dd"
        let remotePlans = try await remote.fetchMealPlans(userId: userId, since: since)
        for bundle in remotePlans {
            if queue.hasPendingMutation(userId: userId, entityType: .mealPlan, recordId: bundle.plan.id) { continue }
            if bundle.plan.deletedAt != nil {
                try? await mealPlanRepository.deletePlannedMeal(id: bundle.plan.id)
            } else {
                let date = dateFmt.date(from: bundle.plan.plannedDate) ?? Date()
                let category = PlannedMealCategory(rawValue: bundle.plan.mealType) ?? .lunch
                let status = PlannedMealStatus(rawValue: bundle.plan.status) ?? .planned
                let items = bundle.items.map { item in
                    PlannedFoodItem(
                        id: item.id,
                        sourceType: PlannedFoodSourceType(rawValue: item.sourceType) ?? .vietnameseDatabase,
                        sourceId: item.sourceId?.uuidString,
                        displayName: item.vietnameseName,
                        quantity: item.servingSizeGrams,
                        servingUnit: "g",
                        nutritionSnapshot: PlannedNutritionSnapshot(
                            calories: item.calories,
                            proteinGrams: item.proteinGrams,
                            carbGrams: item.carbGrams,
                            fatGrams: item.fatGrams,
                            fiberGrams: item.fiberGrams
                        )
                    )
                }
                try await mealPlanRepository.savePlannedMeal(PlannedMeal(
                    id: bundle.plan.id,
                    scheduledDate: date,
                    mealCategory: category,
                    foodItems: items,
                    notes: bundle.plan.notes,
                    status: status,
                    linkedDiaryRecordId: bundle.plan.loggedMealId,
                    updatedAt: bundle.plan.updatedAt
                ))
            }
        }

        // 8. Packaged Foods
        let remotePackaged = try await remote.fetchPackagedFoods(userId: userId, since: since)
        for p in remotePackaged {
            if queue.hasPendingMutation(userId: userId, entityType: .packagedFood, recordId: p.id) { continue }
            if p.deletedAt != nil {
                try? await packagedFoodRepository.delete(id: p.id)
            } else {
                let serving = PackagedFoodServing(
                    servingSize: p.servingSizeGrams,
                    servingUnit: p.servingUnit,
                    servingGramsEquivalent: p.servingSizeGrams
                )
                let nutrition = PackagedFoodNutrition(
                    calories: p.calories,
                    proteinGrams: p.proteinGrams,
                    carbGrams: p.carbGrams,
                    fatGrams: p.fatGrams,
                    fiberGrams: p.fiberGrams
                )
                try await packagedFoodRepository.save(PackagedFood(
                    id: p.id,
                    barcode: p.barcode,
                    barcodeType: BarcodeType(rawValue: p.barcodeType) ?? .ean13,
                    productName: p.productName,
                    brand: p.brand,
                    serving: serving,
                    nutrition: nutrition,
                    isFavorite: p.isFavorite,
                    lastScannedAt: p.lastScannedAt,
                    updatedAt: p.updatedAt
                ))
            }
        }
    }
}
