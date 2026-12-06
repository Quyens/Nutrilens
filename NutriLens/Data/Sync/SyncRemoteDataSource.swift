//
//  SyncRemoteDataSource.swift
//  NutriLens
//
//  Protocol & Supabase PostgREST implementation for remote synchronization.
//

import Foundation
import Supabase

public protocol SyncRemoteDataSourceProtocol: Sendable {
    var isAvailable: Bool { get }

    func upsertProfile(_ dto: ProfileDTO) async throws
    func fetchProfile(userId: UUID) async throws -> ProfileDTO?

    func upsertPreferences(_ dto: UserPreferencesDTO) async throws
    func fetchPreferences(userId: UUID) async throws -> UserPreferencesDTO?

    func upsertMeal(_ bundle: MealBundlePayload) async throws
    func softDeleteMeal(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchMeals(userId: UUID, since: Date?) async throws -> [MealBundlePayload]

    func upsertHydration(_ dto: HydrationDTO) async throws
    func softDeleteHydration(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchHydrations(userId: UUID, since: Date?) async throws -> [HydrationDTO]

    func upsertCustomFood(_ dto: CustomFoodDTO) async throws
    func softDeleteCustomFood(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchCustomFoods(userId: UUID, since: Date?) async throws -> [CustomFoodDTO]

    func upsertRecipe(_ bundle: RecipeBundlePayload) async throws
    func softDeleteRecipe(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchRecipes(userId: UUID, since: Date?) async throws -> [RecipeBundlePayload]

    func upsertMealPlan(_ bundle: MealPlanBundlePayload) async throws
    func softDeleteMealPlan(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchMealPlans(userId: UUID, since: Date?) async throws -> [MealPlanBundlePayload]

    func upsertPackagedFood(_ dto: PackagedFoodDTO) async throws
    func softDeletePackagedFood(id: UUID, userId: UUID, deletedAt: Date) async throws
    func fetchPackagedFoods(userId: UUID, since: Date?) async throws -> [PackagedFoodDTO]
}

public final class SupabaseSyncRemoteDataSource: SyncRemoteDataSourceProtocol, @unchecked Sendable {
    private let clientProvider: SupabaseClientProvider
    private let isoFormatter: ISO8601DateFormatter

    public var isAvailable: Bool {
        clientProvider.isAvailable
    }

    public init(clientProvider: SupabaseClientProvider) {
        self.clientProvider = clientProvider
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.isoFormatter = fmt
    }

    private func requireClient() throws -> SupabaseClient {
        guard let client = clientProvider.client else {
            throw AppError.dataPersistenceFailed("Supabase client is not configured.")
        }
        return client
    }

    public func upsertProfile(_ dto: ProfileDTO) async throws {
        let client = try requireClient()
        try await client.from("profiles").upsert(dto).execute()
    }

    public func fetchProfile(userId: UUID) async throws -> ProfileDTO? {
        let client = try requireClient()
        let rows: [ProfileDTO] = try await client
            .from("profiles")
            .select()
            .eq("id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    public func upsertPreferences(_ dto: UserPreferencesDTO) async throws {
        let client = try requireClient()
        try await client.from("user_preferences").upsert(dto, onConflict: "user_id").execute()
    }

    public func fetchPreferences(userId: UUID) async throws -> UserPreferencesDTO? {
        let client = try requireClient()
        let rows: [UserPreferencesDTO] = try await client
            .from("user_preferences")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    public func upsertMeal(_ bundle: MealBundlePayload) async throws {
        let client = try requireClient()
        try await client.from("meals").upsert(bundle.meal).execute()
        // Replace meal_items idempotently for this meal
        try await client
            .from("meal_items")
            .delete()
            .eq("meal_id", value: bundle.meal.id.uuidString.lowercased())
            .execute()
        if !bundle.items.isEmpty {
            try await client.from("meal_items").upsert(bundle.items).execute()
        }
    }

    public func softDeleteMeal(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("meals")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchMeals(userId: UUID, since: Date?) async throws -> [MealBundlePayload] {
        let client = try requireClient()
        var query = client
            .from("meals")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        let meals: [MealDTO] = try await query.execute().value
        guard !meals.isEmpty else { return [] }

        let mealIds = meals.map { $0.id.uuidString.lowercased() }
        let items: [MealItemDTO] = try await client
            .from("meal_items")
            .select()
            .in("meal_id", values: mealIds)
            .execute()
            .value
        let grouped = Dictionary(grouping: items, by: { $0.mealId })
        return meals.map { MealBundlePayload(meal: $0, items: grouped[$0.id] ?? []) }
    }

    public func upsertHydration(_ dto: HydrationDTO) async throws {
        let client = try requireClient()
        try await client.from("hydration_records").upsert(dto).execute()
    }

    public func softDeleteHydration(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("hydration_records")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchHydrations(userId: UUID, since: Date?) async throws -> [HydrationDTO] {
        let client = try requireClient()
        var query = client
            .from("hydration_records")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        return try await query.execute().value
    }

    public func upsertCustomFood(_ dto: CustomFoodDTO) async throws {
        let client = try requireClient()
        try await client.from("custom_foods").upsert(dto).execute()
    }

    public func softDeleteCustomFood(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("custom_foods")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchCustomFoods(userId: UUID, since: Date?) async throws -> [CustomFoodDTO] {
        let client = try requireClient()
        var query = client
            .from("custom_foods")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        return try await query.execute().value
    }

    public func upsertRecipe(_ bundle: RecipeBundlePayload) async throws {
        let client = try requireClient()
        try await client.from("recipes").upsert(bundle.recipe).execute()
        try await client
            .from("recipe_ingredients")
            .delete()
            .eq("recipe_id", value: bundle.recipe.id.uuidString.lowercased())
            .execute()
        if !bundle.ingredients.isEmpty {
            try await client.from("recipe_ingredients").upsert(bundle.ingredients).execute()
        }
    }

    public func softDeleteRecipe(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("recipes")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchRecipes(userId: UUID, since: Date?) async throws -> [RecipeBundlePayload] {
        let client = try requireClient()
        var query = client
            .from("recipes")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        let recipes: [RecipeDTO] = try await query.execute().value
        guard !recipes.isEmpty else { return [] }

        let ids = recipes.map { $0.id.uuidString.lowercased() }
        let ingredients: [RecipeIngredientDTO] = try await client
            .from("recipe_ingredients")
            .select()
            .in("recipe_id", values: ids)
            .execute()
            .value
        let grouped = Dictionary(grouping: ingredients, by: { $0.recipeId })
        return recipes.map { RecipeBundlePayload(recipe: $0, ingredients: grouped[$0.id] ?? []) }
    }

    public func upsertMealPlan(_ bundle: MealPlanBundlePayload) async throws {
        let client = try requireClient()
        try await client.from("meal_plans").upsert(bundle.plan).execute()
        try await client
            .from("meal_plan_items")
            .delete()
            .eq("meal_plan_id", value: bundle.plan.id.uuidString.lowercased())
            .execute()
        if !bundle.items.isEmpty {
            try await client.from("meal_plan_items").upsert(bundle.items).execute()
        }
    }

    public func softDeleteMealPlan(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("meal_plans")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchMealPlans(userId: UUID, since: Date?) async throws -> [MealPlanBundlePayload] {
        let client = try requireClient()
        var query = client
            .from("meal_plans")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        let plans: [MealPlanDTO] = try await query.execute().value
        guard !plans.isEmpty else { return [] }

        let ids = plans.map { $0.id.uuidString.lowercased() }
        let items: [MealPlanItemDTO] = try await client
            .from("meal_plan_items")
            .select()
            .in("meal_plan_id", values: ids)
            .execute()
            .value
        let grouped = Dictionary(grouping: items, by: { $0.mealPlanId })
        return plans.map { MealPlanBundlePayload(plan: $0, items: grouped[$0.id] ?? []) }
    }

    public func upsertPackagedFood(_ dto: PackagedFoodDTO) async throws {
        let client = try requireClient()
        try await client.from("packaged_foods").upsert(dto, onConflict: "user_id,barcode").execute()
    }

    public func softDeletePackagedFood(id: UUID, userId: UUID, deletedAt: Date) async throws {
        let client = try requireClient()
        try await client
            .from("packaged_foods")
            .update(["deleted_at": isoFormatter.string(from: deletedAt)])
            .eq("id", value: id.uuidString.lowercased())
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func fetchPackagedFoods(userId: UUID, since: Date?) async throws -> [PackagedFoodDTO] {
        let client = try requireClient()
        var query = client
            .from("packaged_foods")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
        if let since {
            query = query.gte("updated_at", value: isoFormatter.string(from: since))
        }
        return try await query.execute().value
    }
}
