//
//  SyncModels.swift
//  NutriLens
//
//  Domain & DTO models for the Offline-First Synchronization Engine.
//

import Foundation

public enum SyncEntityType: String, Codable, CaseIterable, Sendable {
    case profile
    case dietaryProfile
    case meal
    case hydration
    case customFood
    case recipe
    case mealPlan
    case packagedFood
}

public enum SyncMutationOperation: String, Codable, Sendable {
    case upsert
    case delete
}

public enum SyncStatus: Equatable, Sendable {
    case signedOut
    case offline
    case syncing
    case synchronized(lastSyncedAt: Date)
    case error(String)

    public var displayText: String {
        switch self {
        case .signedOut:
            return "Chế độ cục bộ (Chưa đăng nhập)"
        case .offline:
            return "Ngoại tuyến — Đang chờ kết nối"
        case .syncing:
            return "Đang đồng bộ đám mây..."
        case .synchronized(let date):
            let fmt = RelativeDateTimeFormatter()
            fmt.locale = Locale(identifier: "vi_VN")
            return "Đã đồng bộ (\(fmt.localizedString(for: date, relativeTo: Date())))"
        case .error(let msg):
            return "Lỗi đồng bộ: \(msg)"
        }
    }
}

public struct PendingSyncMutation: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let userId: UUID
    public let entityType: SyncEntityType
    public let recordId: UUID
    public var operation: SyncMutationOperation
    public var payloadJSON: Data?
    public var clientVersion: Int
    public let enqueuedAt: Date
    public var updatedAt: Date
    public var retryCount: Int
    public var lastError: String?

    public init(
        id: UUID = UUID(),
        userId: UUID,
        entityType: SyncEntityType,
        recordId: UUID,
        operation: SyncMutationOperation,
        payloadJSON: Data? = nil,
        clientVersion: Int = 1,
        enqueuedAt: Date = Date(),
        updatedAt: Date = Date(),
        retryCount: Int = 0,
        lastError: String? = nil
    ) {
        self.id = id
        self.userId = userId
        self.entityType = entityType
        self.recordId = recordId
        self.operation = operation
        self.payloadJSON = payloadJSON
        self.clientVersion = clientVersion
        self.enqueuedAt = enqueuedAt
        self.updatedAt = updatedAt
        self.retryCount = retryCount
        self.lastError = lastError
    }
}

/// Documented Conflict Resolution Policy:
/// 1. If a record has an unpushed local pending mutation, local changes take precedence until uploaded.
/// 2. Otherwise, compare server `version` and `updatedAt` with a 5-second clock-skew tolerance.
/// 3. Soft-delete tombstones (`deletedAt != nil`) propagate deletions safely without resurrecting deleted rows.
public enum SyncConflictPolicy {
    public static let clockSkewToleranceSeconds: TimeInterval = 5.0

    public enum Resolution: Equatable, Sendable {
        case keepLocal
        case acceptRemote
    }

    public static func resolve(
        localUpdatedAt: Date?,
        localVersion: Int,
        hasPendingLocalMutation: Bool,
        remoteUpdatedAt: Date,
        remoteVersion: Int
    ) -> Resolution {
        if hasPendingLocalMutation {
            return .keepLocal
        }
        guard let localUpdatedAt else {
            return .acceptRemote
        }
        if remoteVersion > localVersion {
            return .acceptRemote
        }
        if remoteVersion == localVersion &&
            remoteUpdatedAt.timeIntervalSince(localUpdatedAt) > clockSkewToleranceSeconds {
            return .acceptRemote
        }
        return .keepLocal
    }
}

// MARK: - PostgreSQL DTOs (1:1 with supabase/migrations/202611300001_initial_schema.sql)

public struct ProfileDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let email: String?
    public let displayName: String
    public let goal: String
    public let dailyCalorieTarget: Double
    public let dailyProteinTargetGrams: Double
    public let dailyCarbTargetGrams: Double
    public let dailyFatTargetGrams: Double
    public let isOnboardingCompleted: Bool
    public let version: Int
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, email, goal, version
        case displayName = "display_name"
        case dailyCalorieTarget = "daily_calorie_target"
        case dailyProteinTargetGrams = "daily_protein_target_grams"
        case dailyCarbTargetGrams = "daily_carb_target_grams"
        case dailyFatTargetGrams = "daily_fat_target_grams"
        case isOnboardingCompleted = "is_onboarding_completed"
        case updatedAt = "updated_at"
    }
}

public struct UserPreferencesDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let preferredCategories: [String]
    public let dislikedIngredients: [String]
    public let declaredAllergens: [String]
    public let dietaryPreferences: [String]
    public let version: Int
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, version
        case userId = "user_id"
        case preferredCategories = "preferred_categories"
        case dislikedIngredients = "disliked_ingredients"
        case declaredAllergens = "declared_allergens"
        case dietaryPreferences = "dietary_preferences"
        case updatedAt = "updated_at"
    }
}

public struct MealDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let recordedAt: Date
    public let mealType: String
    public let notes: String?
    public let localImagePath: String?
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, notes, version
        case userId = "user_id"
        case recordedAt = "recorded_at"
        case mealType = "meal_type"
        case localImagePath = "local_image_path"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}

public struct MealItemDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let mealId: UUID
    public let userId: UUID
    public let name: String
    public let vietnameseName: String
    public let confidence: Double
    public let servingSizeGrams: Double
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let fiberGrams: Double

    enum CodingKeys: String, CodingKey {
        case id, name, confidence, calories
        case mealId = "meal_id"
        case userId = "user_id"
        case vietnameseName = "vietnamese_name"
        case servingSizeGrams = "serving_size_grams"
        case proteinGrams = "protein_grams"
        case carbGrams = "carb_grams"
        case fatGrams = "fat_grams"
        case fiberGrams = "fiber_grams"
    }
}

public struct MealBundlePayload: Codable, Sendable, Equatable {
    public let meal: MealDTO
    public let items: [MealItemDTO]
}

public struct HydrationDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let recordedAt: Date
    public let amountLiters: Double
    public let notes: String?
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, notes, version
        case userId = "user_id"
        case recordedAt = "recorded_at"
        case amountLiters = "amount_liters"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}

public struct CustomFoodDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let name: String
    public let category: String
    public let brand: String?
    public let servingUnit: String
    public let servingSizeGrams: Double
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let fiberGrams: Double
    public let notes: String?
    public let isFavorite: Bool
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, category, brand, calories, notes, version
        case userId = "user_id"
        case servingUnit = "serving_unit"
        case servingSizeGrams = "serving_size_grams"
        case proteinGrams = "protein_grams"
        case carbGrams = "carb_grams"
        case fatGrams = "fat_grams"
        case fiberGrams = "fiber_grams"
        case isFavorite = "is_favorite"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}

public struct RecipeDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let name: String
    public let category: String
    public let servings: Int
    public let instructions: String?
    public let notes: String?
    public let isFavorite: Bool
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, category, servings, instructions, notes, version
        case userId = "user_id"
        case isFavorite = "is_favorite"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}

public struct RecipeIngredientDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let recipeId: UUID
    public let userId: UUID
    public let name: String
    public let quantity: Double
    public let unit: String
    public let gramsEquivalent: Double
    public let caloriesPer100g: Double
    public let proteinPer100g: Double
    public let carbPer100g: Double
    public let fatPer100g: Double
    public let fiberPer100g: Double

    enum CodingKeys: String, CodingKey {
        case id, name, quantity, unit
        case recipeId = "recipe_id"
        case userId = "user_id"
        case gramsEquivalent = "grams_equivalent"
        case caloriesPer100g = "calories_per_100g"
        case proteinPer100g = "protein_per_100g"
        case carbPer100g = "carb_per_100g"
        case fatPer100g = "fat_per_100g"
        case fiberPer100g = "fiber_per_100g"
    }
}

public struct RecipeBundlePayload: Codable, Sendable, Equatable {
    public let recipe: RecipeDTO
    public let ingredients: [RecipeIngredientDTO]
}

public struct MealPlanDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let plannedDate: String // yyyy-MM-dd
    public let mealType: String
    public let status: String
    public let notes: String?
    public let loggedMealId: UUID?
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, status, notes, version
        case userId = "user_id"
        case plannedDate = "planned_date"
        case mealType = "meal_type"
        case loggedMealId = "logged_meal_id"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}

public struct MealPlanItemDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let mealPlanId: UUID
    public let userId: UUID
    public let name: String
    public let vietnameseName: String
    public let servingSizeGrams: Double
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let fiberGrams: Double
    public let sourceType: String
    public let sourceId: UUID?

    enum CodingKeys: String, CodingKey {
        case id, name, calories
        case mealPlanId = "meal_plan_id"
        case userId = "user_id"
        case vietnameseName = "vietnamese_name"
        case servingSizeGrams = "serving_size_grams"
        case proteinGrams = "protein_grams"
        case carbGrams = "carb_grams"
        case fatGrams = "fat_grams"
        case fiberGrams = "fiber_grams"
        case sourceType = "source_type"
        case sourceId = "source_id"
    }
}

public struct MealPlanBundlePayload: Codable, Sendable, Equatable {
    public let plan: MealPlanDTO
    public let items: [MealPlanItemDTO]
}

public struct PackagedFoodDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let userId: UUID
    public let barcode: String
    public let barcodeType: String
    public let productName: String
    public let brand: String?
    public let servingSizeGrams: Double
    public let servingUnit: String
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let fiberGrams: Double
    public let isFavorite: Bool
    public let lastScannedAt: Date?
    public let version: Int
    public let deletedAt: Date?
    public let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, barcode, brand, calories, version
        case userId = "user_id"
        case barcodeType = "barcode_type"
        case productName = "product_name"
        case servingSizeGrams = "serving_size_grams"
        case servingUnit = "serving_unit"
        case proteinGrams = "protein_grams"
        case carbGrams = "carb_grams"
        case fatGrams = "fat_grams"
        case fiberGrams = "fiber_grams"
        case isFavorite = "is_favorite"
        case lastScannedAt = "last_scanned_at"
        case deletedAt = "deleted_at"
        case updatedAt = "updated_at"
    }
}
