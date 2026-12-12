//
//  V2FeaturesTests.swift
//  NutriLensTests
//
//  Unit tests for NutriLens V2.0 Big Update:
//  - Offline Vietnamese Natural-Language Meal Parser
//  - Offline NutriCoach Macro-Gap Engine
//  - Weight, BMI, Mifflin-St Jeor BMR/TDEE & Daily Streak
//  - Interactive Widget +250ml water increment
//

import XCTest
@testable import NutriLens

final class V2FeaturesTests: XCTestCase {

    func testOfflineVietnameseMealParserMultiDish() {
        let items = NutriLensAPIClient.parseMealTextOffline("1 tô phở bò và 1 ly cà phê sữa đá")
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].canonicalSlug, "pho")
        XCTAssertEqual(items[1].canonicalSlug, "ca_phe_sua_da")
        XCTAssertEqual(items[0].calories + items[1].calories, 590)
    }

    func testOfflineNutriCoachDetectsProteinDeficit() {
        let ctx = CoachNutritionContext(
            consumedCalories: 1200,
            targetCalories: 2000,
            consumedProteinGrams: 50,
            targetProteinGrams: 110,
            consumedCarbGrams: 160,
            targetCarbGrams: 250,
            consumedFatGrams: 40,
            targetFatGrams: 65,
            waterMl: 1000,
            waterGoalMl: 2000
        )
        let reply = NutriLensAPIClient.offlineCoachReply(context: ctx)
        XCTAssertEqual(reply.remainingCalories, 800)
        XCTAssertEqual(reply.remainingProteinGrams, 60)
        XCTAssertFalse(reply.suggestedDishes.isEmpty)

        let capReply = NutriLensAPIClient.offlineCoachReply(message: "Gợi ý bữa tối dưới 500 kcal", context: ctx)
        let dishReply = NutriLensAPIClient.offlineCoachReply(message: "Phở bò bao nhiêu calo?", context: ctx)
        let proteinReply = NutriLensAPIClient.offlineCoachReply(message: "Đánh giá lượng đạm hôm nay", context: ctx)

        XCTAssertNotEqual(capReply.reply, dishReply.reply)
        XCTAssertNotEqual(dishReply.reply, proteinReply.reply)
        XCTAssertTrue(capReply.reply.contains("500 kcal"))
        XCTAssertTrue(dishReply.reply.contains("480 kcal"))
        XCTAssertTrue(proteinReply.reply.contains("đạm"))
    }

    func testWeightBMIAndBMRTDEECalculation() {
        let entry = WeightLogEntry(weightKg: 68.0, heightCm: 172.0)
        XCTAssertEqual(entry.bmi, 23.0, accuracy: 0.1)
        let bmr = WeightAndStreakService.computeBMR(weightKg: 68.0, heightCm: 172.0, age: 22, isMale: true)
        let tdee = WeightAndStreakService.computeTDEE(bmr: bmr, activityFactor: 1.55)
        XCTAssertGreaterThan(bmr, 1500)
        XCTAssertGreaterThan(tdee, bmr)
    }

    func testDailyStreakAndWidgetWaterIncrement() {
        let streak = WeightAndStreakService.markDayLogged(Date())
        XCTAssertGreaterThanOrEqual(streak, 1)

        let baseline = DailyNutritionWidgetSnapshot(
            consumedCalories: 1000,
            calorieGoal: 2000,
            proteinGrams: 60,
            carbGrams: 120,
            fatGrams: 30,
            waterMl: 1000,
            waterGoalMl: 2000,
            mealCount: 2,
            streakDays: streak
        )
        WidgetSnapshotService.save(baseline)
        WidgetSnapshotService.incrementWater(byMl: 250)
        let reloaded = WidgetSnapshotService.load()
        XCTAssertEqual(reloaded?.waterMl, 1250)
        XCTAssertEqual(reloaded?.streakDays, streak)
    }
}
