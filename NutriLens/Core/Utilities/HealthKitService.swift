//
//  HealthKitService.swift
//  NutriLens
//
//  Two-way Apple HealthKit integration for dietary calories, macros, water, and body weight.
//  Gracefully no-ops on simulators or devices without HealthKit authorization.
//

import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

public final class HealthKitService: @unchecked Sendable {
    public static let shared = HealthKitService()
    public static let syncEnabledKey = "nutrilens.healthkit.sync_enabled"

    #if canImport(HealthKit)
    private let store = HKHealthStore()
    #endif

    public var isAvailable: Bool {
        #if canImport(HealthKit)
        return HKHealthStore.isHealthDataAvailable()
        #else
        return false
        #endif
    }

    public var isSyncEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.syncEnabledKey)
    }

    public func requestAuthorization() async -> Bool {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let typesToShare: Set<HKSampleType> = Set([
            HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed),
            HKQuantityType.quantityType(forIdentifier: .dietaryProtein),
            HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates),
            HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal),
            HKQuantityType.quantityType(forIdentifier: .dietaryWater),
            HKQuantityType.quantityType(forIdentifier: .bodyMass)
        ].compactMap { $0 })

        let typesToRead: Set<HKObjectType> = Set([
            HKQuantityType.quantityType(forIdentifier: .bodyMass),
            HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)
        ].compactMap { $0 })

        return await withCheckedContinuation { continuation in
            store.requestAuthorization(toShare: typesToShare, read: typesToRead) { success, _ in
                continuation.resume(returning: success)
            }
        }
        #else
        return false
        #endif
    }

    public func saveMealNutrition(calories: Double, proteinGrams: Double, carbGrams: Double, fatGrams: Double, date: Date = Date()) async {
        #if canImport(HealthKit)
        guard isSyncEnabled, HKHealthStore.isHealthDataAvailable() else { return }
        var samples: [HKQuantitySample] = []
        if let t = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed), calories > 0 {
            samples.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: calories), start: date, end: date))
        }
        if let t = HKQuantityType.quantityType(forIdentifier: .dietaryProtein), proteinGrams > 0 {
            samples.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: .gram(), doubleValue: proteinGrams), start: date, end: date))
        }
        if let t = HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates), carbGrams > 0 {
            samples.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: .gram(), doubleValue: carbGrams), start: date, end: date))
        }
        if let t = HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal), fatGrams > 0 {
            samples.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: .gram(), doubleValue: fatGrams), start: date, end: date))
        }
        guard !samples.isEmpty else { return }
        _ = try? await store.save(samples)
        #endif
    }

    public func saveWaterIntake(milliliters: Double, date: Date = Date()) async {
        #if canImport(HealthKit)
        guard isSyncEnabled, HKHealthStore.isHealthDataAvailable(), milliliters > 0,
              let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return }
        let sample = HKQuantitySample(
            type: waterType,
            quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: milliliters),
            start: date,
            end: date
        )
        _ = try? await store.save(sample)
        #endif
    }

    public func saveBodyWeight(kilograms: Double, date: Date = Date()) async {
        #if canImport(HealthKit)
        guard isSyncEnabled, HKHealthStore.isHealthDataAvailable(), kilograms > 20,
              let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return }
        let sample = HKQuantitySample(
            type: weightType,
            quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms),
            start: date,
            end: date
        )
        _ = try? await store.save(sample)
        #endif
    }
}
