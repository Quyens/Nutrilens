//
//  WidgetSnapshotService.swift
//  NutriLens
//
//  Shared daily nutrition snapshot persisted in App Group UserDefaults
//  for consumption by the NutriLensWidget Home Screen extension.
//

import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

public struct DailyNutritionWidgetSnapshot: Codable, Equatable, Sendable {
    public let consumedCalories: Int
    public let calorieGoal: Int
    public let proteinGrams: Int
    public let carbGrams: Int
    public let fatGrams: Int
    public let waterMl: Int
    public let waterGoalMl: Int
    public let mealCount: Int
    public let streakDays: Int
    public let updatedAt: Date

    public init(
        consumedCalories: Int,
        calorieGoal: Int,
        proteinGrams: Int,
        carbGrams: Int,
        fatGrams: Int,
        waterMl: Int,
        waterGoalMl: Int,
        mealCount: Int,
        streakDays: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.consumedCalories = consumedCalories
        self.calorieGoal = max(1, calorieGoal)
        self.proteinGrams = max(0, proteinGrams)
        self.carbGrams = max(0, carbGrams)
        self.fatGrams = max(0, fatGrams)
        self.waterMl = max(0, waterMl)
        self.waterGoalMl = max(1, waterGoalMl)
        self.mealCount = max(0, mealCount)
        self.streakDays = max(0, streakDays)
        self.updatedAt = updatedAt
    }

    public var calorieProgress: Double {
        min(1.0, max(0.0, Double(consumedCalories) / Double(max(1, calorieGoal))))
    }

    public var remainingCalories: Int {
        max(0, calorieGoal - consumedCalories)
    }

    public var waterProgress: Double {
        min(1.0, max(0.0, Double(waterMl) / Double(max(1, waterGoalMl))))
    }

    public static let placeholder = DailyNutritionWidgetSnapshot(
        consumedCalories: 1320,
        calorieGoal: 2000,
        proteinGrams: 72,
        carbGrams: 158,
        fatGrams: 44,
        waterMl: 1400,
        waterGoalMl: 2000,
        mealCount: 3,
        streakDays: 5
    )
}

public enum WidgetSnapshotService {
    public static let appGroupIdentifier = "group.com.leonb.nutrilens.app"
    private static let snapshotStorageKey = "nutrilens.widget.daily_snapshot"

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    public static func save(_ snapshot: DailyNutritionWidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        sharedDefaults.set(data, forKey: snapshotStorageKey)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    public static func load() -> DailyNutritionWidgetSnapshot? {
        guard let data = sharedDefaults.data(forKey: snapshotStorageKey),
              let decoded = try? JSONDecoder().decode(DailyNutritionWidgetSnapshot.self, from: data) else {
            return nil
        }
        if !Calendar.current.isDateInToday(decoded.updatedAt) {
            return DailyNutritionWidgetSnapshot(
                consumedCalories: 0,
                calorieGoal: decoded.calorieGoal,
                proteinGrams: 0,
                carbGrams: 0,
                fatGrams: 0,
                waterMl: 0,
                waterGoalMl: decoded.waterGoalMl,
                mealCount: 0,
                streakDays: decoded.streakDays,
                updatedAt: Date()
            )
        }
        return decoded
    }

    /// Increments today's water intake directly from Interactive Widget AppIntent (+250ml).
    public static func incrementWater(byMl deltaMl: Int) {
        let base = load() ?? .placeholder
        let updated = DailyNutritionWidgetSnapshot(
            consumedCalories: base.consumedCalories,
            calorieGoal: base.calorieGoal,
            proteinGrams: base.proteinGrams,
            carbGrams: base.carbGrams,
            fatGrams: base.fatGrams,
            waterMl: min(5000, base.waterMl + max(0, deltaMl)),
            waterGoalMl: base.waterGoalMl,
            mealCount: base.mealCount,
            streakDays: base.streakDays,
            updatedAt: Date()
        )
        save(updated)
    }
}
