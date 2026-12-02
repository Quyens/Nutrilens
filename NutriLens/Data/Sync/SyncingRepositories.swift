//
//  SyncingRepositories.swift
//  NutriLens
//
//  Clean Architecture decorator repositories that perform local-first writes
//  to SwiftData/UserDefaults and enqueue mutations to SyncEngine when authenticated.
//

import Foundation

public final class SyncingMealRepository: MealRepositoryProtocol, @unchecked Sendable {
    private let local: MealRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: MealRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func fetchMeals(for date: Date) async throws -> [MealRecord] {
        try await local.fetchMeals(for: date)
    }

    public func fetchMeals(from startDate: Date, to endDate: Date) async throws -> [MealRecord] {
        try await local.fetchMeals(from: startDate, to: endDate)
    }

    public func fetchAllMeals() async throws -> [MealRecord] {
        try await local.fetchAllMeals()
    }

    public func fetchDailySummary(for date: Date) async throws -> NutritionSummary {
        try await local.fetchDailySummary(for: date)
    }

    public func saveMeal(_ meal: MealRecord) async throws {
        try await local.saveMeal(meal)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealUpsert(meal, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func updateMeal(_ meal: MealRecord) async throws {
        try await local.updateMeal(meal)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealUpsert(meal, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func deleteMeal(id: UUID) async throws {
        try await local.deleteMeal(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }
}

public final class SyncingUserRepository: UserRepositoryProtocol, @unchecked Sendable {
    private let local: UserRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: UserRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func getUserProfile() async throws -> UserProfile {
        try await local.getUserProfile()
    }

    public func saveUserProfile(_ profile: UserProfile) async throws {
        try await local.saveUserProfile(profile)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueProfileUpsert(profile, userId: userId, email: nil)
            Task { await engine.synchronizeNow() }
        }
    }
}

public final class SyncingUserDietaryProfileRepository: UserDietaryProfileRepositoryProtocol, @unchecked Sendable {
    private let local: UserDietaryProfileRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: UserDietaryProfileRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func getDietaryProfile() async throws -> UserDietaryProfile {
        try await local.getDietaryProfile()
    }

    public func saveDietaryProfile(_ profile: UserDietaryProfile) async throws {
        try await local.saveDietaryProfile(profile)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueDietaryProfileUpsert(profile, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func clearDietaryProfile() async throws {
        try await local.clearDietaryProfile()
    }
}

public final class SyncingHydrationRepository: HydrationRepositoryProtocol, @unchecked Sendable {
    private let local: HydrationRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: HydrationRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func fetchHydration(for date: Date) async throws -> [HydrationRecord] {
        try await local.fetchHydration(for: date)
    }

    public func fetchHydration(from startDate: Date, to endDate: Date) async throws -> [HydrationRecord] {
        try await local.fetchHydration(from: startDate, to: endDate)
    }

    public func fetchDailyTotal(for date: Date) async throws -> Double {
        try await local.fetchDailyTotal(for: date)
    }

    public func saveHydration(_ record: HydrationRecord) async throws {
        try await local.saveHydration(record)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueHydrationUpsert(record, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func deleteHydration(id: UUID) async throws {
        try await local.deleteHydration(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueHydrationDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func migrateLegacyUserDefaultsIfNeeded() async throws {
        try await local.migrateLegacyUserDefaultsIfNeeded()
    }
}

public final class SyncingCustomFoodRepository: CustomFoodRepositoryProtocol, @unchecked Sendable {
    private let local: CustomFoodRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: CustomFoodRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func fetchAllCustomFoods() async throws -> [CustomFood] {
        try await local.fetchAllCustomFoods()
    }

    public func fetchCustomFood(id: UUID) async throws -> CustomFood? {
        try await local.fetchCustomFood(id: id)
    }

    public func saveCustomFood(_ food: CustomFood) async throws {
        try await local.saveCustomFood(food)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueCustomFoodUpsert(food, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func updateCustomFood(_ food: CustomFood) async throws {
        try await local.updateCustomFood(food)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueCustomFoodUpsert(food, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func deleteCustomFood(id: UUID) async throws {
        try await local.deleteCustomFood(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueCustomFoodDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func toggleFavorite(id: UUID) async throws {
        try await local.toggleFavorite(id: id)
        if let updated = try await local.fetchCustomFood(id: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueueCustomFoodUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
    }

    public func searchCustomFoods(query: String) async throws -> [CustomFood] {
        try await local.searchCustomFoods(query: query)
    }
}

public final class SyncingRecipeRepository: RecipeRepositoryProtocol, @unchecked Sendable {
    private let local: RecipeRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: RecipeRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func fetchAllRecipes() async throws -> [Recipe] {
        try await local.fetchAllRecipes()
    }

    public func fetchRecipe(id: UUID) async throws -> Recipe? {
        try await local.fetchRecipe(id: id)
    }

    public func saveRecipe(_ recipe: Recipe) async throws {
        try await local.saveRecipe(recipe)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueRecipeUpsert(recipe, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func updateRecipe(_ recipe: Recipe) async throws {
        try await local.updateRecipe(recipe)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueRecipeUpsert(recipe, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func deleteRecipe(id: UUID) async throws {
        try await local.deleteRecipe(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueRecipeDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func toggleFavorite(id: UUID) async throws {
        try await local.toggleFavorite(id: id)
        if let updated = try await local.fetchRecipe(id: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueueRecipeUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
    }

    public func searchRecipes(query: String) async throws -> [Recipe] {
        try await local.searchRecipes(query: query)
    }
}

public final class SyncingMealPlanRepository: MealPlanRepositoryProtocol, @unchecked Sendable {
    private let local: MealPlanRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: MealPlanRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func getPlannedMeals(forWeekStarting weekStartDate: Date, weekEndDate: Date) async throws -> [PlannedMeal] {
        try await local.getPlannedMeals(forWeekStarting: weekStartDate, weekEndDate: weekEndDate)
    }

    public func getPlannedMeals(forDay date: Date) async throws -> [PlannedMeal] {
        try await local.getPlannedMeals(forDay: date)
    }

    public func getPlannedMeal(byId id: UUID) async throws -> PlannedMeal? {
        try await local.getPlannedMeal(byId: id)
    }

    public func savePlannedMeal(_ meal: PlannedMeal) async throws {
        try await local.savePlannedMeal(meal)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealPlanUpsert(meal, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func updatePlannedMeal(_ meal: PlannedMeal) async throws {
        try await local.updatePlannedMeal(meal)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealPlanUpsert(meal, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func deletePlannedMeal(id: UUID) async throws {
        try await local.deletePlannedMeal(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueueMealPlanDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func markMealCompleted(id: UUID, linkedDiaryRecordId: UUID) async throws {
        try await local.markMealCompleted(id: id, linkedDiaryRecordId: linkedDiaryRecordId)
        if let updated = try await local.getPlannedMeal(byId: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueueMealPlanUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
    }

    public func markMealSkipped(id: UUID) async throws {
        try await local.markMealSkipped(id: id)
        if let updated = try await local.getPlannedMeal(byId: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueueMealPlanUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
    }

    public func restorePlannedStatus(id: UUID) async throws {
        try await local.restorePlannedStatus(id: id)
        if let updated = try await local.getPlannedMeal(byId: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueueMealPlanUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
    }

    public func getWeeklyPlan(forWeekContaining date: Date) async throws -> WeeklyMealPlan {
        try await local.getWeeklyPlan(forWeekContaining: date)
    }
}

public final class SyncingPackagedFoodRepository: PackagedFoodRepositoryProtocol, @unchecked Sendable {
    private let local: PackagedFoodRepositoryProtocol
    private let getSyncEngine: @MainActor () -> SyncEngine?

    public init(local: PackagedFoodRepositoryProtocol, getSyncEngine: @escaping @MainActor () -> SyncEngine?) {
        self.local = local
        self.getSyncEngine = getSyncEngine
    }

    public func lookup(barcode: String) async throws -> BarcodeLookupResult {
        try await local.lookup(barcode: barcode)
    }

    public func fetchAll() async throws -> [PackagedFood] {
        try await local.fetchAll()
    }

    public func fetchById(id: UUID) async throws -> PackagedFood? {
        try await local.fetchById(id: id)
    }

    public func fetchByBarcode(barcode: String) async throws -> PackagedFood? {
        try await local.fetchByBarcode(barcode: barcode)
    }

    public func search(query: String) async throws -> [PackagedFood] {
        try await local.search(query: query)
    }

    public func save(_ food: PackagedFood) async throws {
        try await local.save(food)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueuePackagedFoodUpsert(food, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func update(_ food: PackagedFood) async throws {
        try await local.update(food)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueuePackagedFoodUpsert(food, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func delete(id: UUID) async throws {
        try await local.delete(id: id)
        await MainActor.run {
            guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
            engine.enqueuePackagedFoodDelete(id: id, userId: userId)
            Task { await engine.synchronizeNow() }
        }
    }

    public func toggleFavorite(id: UUID) async throws -> Bool {
        let result = try await local.toggleFavorite(id: id)
        if let updated = try await local.fetchById(id: id) {
            await MainActor.run {
                guard let engine = getSyncEngine(), let userId = engine.activeUserId else { return }
                engine.enqueuePackagedFoodUpsert(updated, userId: userId)
                Task { await engine.synchronizeNow() }
            }
        }
        return result
    }

    public func recordScan(barcode: String) async throws {
        try await local.recordScan(barcode: barcode)
    }

    public func fetchRecentScans(limit: Int) async throws -> [PackagedFood] {
        try await local.fetchRecentScans(limit: limit)
    }
}
