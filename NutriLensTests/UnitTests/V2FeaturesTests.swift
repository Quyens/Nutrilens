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

    func testV3HealthGuardAllergenAndConditionScoring() {
        let profile = HealthGuardProfile(
            conditions: [.hypertensionLowSodium, .goutLowPurine],
            allergens: [.seafood]
        )
        let eval = HealthGuardEngine.evaluate(
            dishName: "Gỏi Cuốn Tôm Thịt",
            calories: 240,
            proteinGrams: 14,
            carbGrams: 28,
            fatGrams: 5,
            remainingCalories: 800,
            profile: profile
        )
        XCTAssertEqual(eval.grade, .caution)
        XCTAssertFalse(eval.allergenAlerts.isEmpty)
        XCTAssertLessThan(eval.score, 55)
    }

    func testV3NutritionLabelOCRAndMenuAnalyzerAndFridgeChef() {
        let label = "Nutrition Facts\nCalories 210 kcal\nProtein 12g\nCarbohydrate 24g\nTotal Fat 7g\nSugars 5g\nSodium 320 mg"
        let parsed = NutritionLabelOCRParser.parseLabelText(label)
        XCTAssertEqual(parsed.calories, 210)
        XCTAssertEqual(parsed.proteinGrams, 12)
        XCTAssertEqual(parsed.carbGrams, 24)
        XCTAssertEqual(parsed.fatGrams, 7)

        let menu = "1. Phở Bò Tái Nạm\n2. Gỏi Cuốn Tôm Thịt\n3. Cơm Tấm Sườn Bì Chả"
        let ranked = MenuOCRAnalyzer.analyzeMenuText(menu, remainingCalories: 500, profile: HealthGuardProfile(conditions: [.fatLoss]))
        XCTAssertGreaterThanOrEqual(ranked.count, 3)
        XCTAssertGreaterThanOrEqual(ranked.first?.evaluation.score ?? 0, ranked.last?.evaluation.score ?? 0)

        let recipes = FridgeChefEngine.recommend(selectedIngredients: ["Trứng", "Cà chua", "Đậu hũ"], remainingCalories: 400)
        XCTAssertFalse(recipes.isEmpty)
        XCTAssertEqual(recipes.first?.recipe.id, "r_trung_sot_ca_chua")
    }

    func testV31BudgetMealPlanAndIntermittentFastingStages() {
        let plan = BudgetMealPlannerEngine.generateWeek(dailyBudgetVND: 100_000, goal: .fatLoss)
        XCTAssertEqual(plan.days.count, 7)
        XCTAssertFalse(plan.groceries.isEmpty)
        XCTAssertTrue(plan.days.allSatisfy { $0.meals.count == 3 })

        XCTAssertEqual(FastingBiologicalStage.stage(forElapsedHours: 2.0), .digestion)
        XCTAssertEqual(FastingBiologicalStage.stage(forElapsedHours: 8.0), .bloodSugarDrop)
        XCTAssertEqual(FastingBiologicalStage.stage(forElapsedHours: 14.0), .fatBurning)
        XCTAssertEqual(FastingBiologicalStage.stage(forElapsedHours: 17.5), .autophagy)
    }
}
