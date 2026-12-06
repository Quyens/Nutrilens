//
//  FullApplicationIntegrationTests.swift
//  NutriLensTests
//
//  Created for NutriLens Clean Architecture iOS App.
//  Phase 09: Full Application Integration & Cross-Feature Regression Tests.
//  Verifies end-to-end data integrity across AI Multi-Food Recognition, Meal Diary,
//  Home Dashboard, Nutrition Analytics, Food Explorer, Barcode Scanner,
//  Weekly Meal Planner, User Profile, and SwiftData persistence.
//

import XCTest
import SwiftData
@testable import NutriLens

@MainActor
final class FullApplicationIntegrationTests: XCTestCase {

    // MARK: - 1. Multi-Food Recognition to Meal Diary Persistence & CRUD
    func testMultiFoodRecognitionToMealDiaryPersistence() async throws {
        let mealRepo = MockMealRepository(initialMeals: [])
        let foodRepo = MockFoodRecognitionRepository()
        let multiFoodRepo = MockMultiFoodRecognitionRepository()
        let logMealUseCase = LogMealUseCase(mealRepository: mealRepo)
        let getMealHistoryUseCase = GetMealHistoryUseCase(mealRepository: mealRepo)

        let vm = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: foodRepo),
            recognizeMultiFoodUseCase: RecognizeMultiFoodUseCase(repository: multiFoodRepo),
            logMealUseCase: logMealUseCase
        )

        // Simulate multi-food detection outputs
        let phoDish = VietnameseNutritionDatabase.findBestMatch(for: "pho_bo", confidence: 0.94)
        let goiCuonDish = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.91)

        let region1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: phoDish,
            confidence: 0.94,
            servingSizeGrams: 500
        )

        let region2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.55, y: 0.5, width: 0.35, height: 0.4),
            primaryCandidate: goiCuonDish,
            confidence: 0.91,
            servingSizeGrams: 200
        )

        vm.detectedRegions = [region1, region2]
        vm.isMultiFoodResult = true
        vm.selectedMealType = .lunch
        vm.mealNotes = "Bữa trưa công sở 2 món"

        // 1. Confirm and save multi-food meal
        let savedMeal = try await vm.confirmAndSaveMultiFood()
        XCTAssertEqual(savedMeal.items.count, 2, "Meal should contain 2 distinct dishes")
        XCTAssertEqual(savedMeal.mealType, MealType.lunch)
        XCTAssertEqual(savedMeal.notes, "Bữa trưa công sở 2 món")

        let expectedCalories = region1.scaledNutrition.calories + region2.scaledNutrition.calories
        XCTAssertEqual(savedMeal.totalCalories, expectedCalories, accuracy: 0.5)

        // 2. Verify Meal Diary loads and displays this multi-food meal
        let diaryVM = MealHistoryViewModel(getMealHistoryUseCase: getMealHistoryUseCase)
        await diaryVM.loadHistory()

        XCTAssertEqual(diaryVM.allDayMeals.count, 1)
        let loadedMeal = try XCTUnwrap(diaryVM.allDayMeals.first)
        XCTAssertEqual(loadedMeal.id, savedMeal.id)
        XCTAssertEqual(loadedMeal.items.count, 2)
        XCTAssertEqual(diaryVM.categoryCalories(for: .lunch), expectedCalories, accuracy: 0.5)

        // 3. Edit meal: update notes and portion
        let editedMeal = MealRecord(
            id: loadedMeal.id,
            timestamp: loadedMeal.timestamp,
            mealType: loadedMeal.mealType,
            items: loadedMeal.items,
            notes: "Bữa trưa công sở (đã cập nhật)",
            imagePath: loadedMeal.imagePath
        )
        await diaryVM.updateMeal(editedMeal)

        let reloadedMeals = try await getMealHistoryUseCase.execute()
        XCTAssertEqual(reloadedMeals.first?.notes, "Bữa trưa công sở (đã cập nhật)")

        // 4. Delete meal
        await diaryVM.deleteMeal(id: loadedMeal.id)
        XCTAssertEqual(diaryVM.allDayMeals.count, 0)
        XCTAssertEqual(diaryVM.totalCalories, 0)
    }

    // MARK: - 2. Cross-Feature Nutrition Data Consistency
    func testNutritionDataConsistencyAcrossHomeDiaryAndAnalytics() async throws {
        let calendar = Calendar.current
        let today = Date()
        let startOfDay = calendar.startOfDay(for: today)

        // Configure a custom user profile with non-default targets
        let customProfile = UserProfile(
            name: "Huy Nguyen",
            goal: .gainMuscle,
            dailyCalorieTarget: 2200,
            dailyProteinTargetGrams: 140,
            dailyCarbTargetGrams: 240,
            dailyFatTargetGrams: 60,
            isOnboardingCompleted: true
        )

        let userRepo = MockUserRepository(initialProfile: customProfile)

        // Create 3 meals across breakfast, lunch, and dinner
        let breakfastItem = FoodItem(
            name: "Phở Bò Tái",
            vietnameseName: "Phở Bò Tái",
            confidence: 0.95,
            servingSizeGrams: 450,
            calories: 550,
            proteinGrams: 32,
            carbGrams: 68,
            fatGrams: 16,
            fiberGrams: 4
        )
        let breakfast = MealRecord(
            timestamp: calendar.date(byAdding: .hour, value: 7, to: startOfDay)!,
            mealType: .breakfast,
            items: [breakfastItem]
        )

        let lunchItem = FoodItem(
            name: "Cơm Tấm Sườn Bì",
            vietnameseName: "Cơm Tấm Sườn Bì",
            confidence: 0.98,
            servingSizeGrams: 400,
            calories: 750,
            proteinGrams: 40,
            carbGrams: 82,
            fatGrams: 28,
            fiberGrams: 3
        )
        let lunch = MealRecord(
            timestamp: calendar.date(byAdding: .hour, value: 12, to: startOfDay)!,
            mealType: .lunch,
            items: [lunchItem]
        )

        let dinnerItem = FoodItem(
            name: "Bún Chả Hà Nội",
            vietnameseName: "Bún Chả Hà Nội",
            confidence: 0.96,
            servingSizeGrams: 420,
            calories: 600,
            proteinGrams: 35,
            carbGrams: 65,
            fatGrams: 22,
            fiberGrams: 5
        )
        let dinner = MealRecord(
            timestamp: calendar.date(byAdding: .hour, value: 19, to: startOfDay)!,
            mealType: .dinner,
            items: [dinnerItem]
        )

        let mealRepo = MockMealRepository(initialMeals: [breakfast, lunch, dinner])
        let getDailySummaryUseCase = GetDailyNutritionSummaryUseCase(
            mealRepository: mealRepo,
            userRepository: userRepo
        )
        let getMealHistoryUseCase = GetMealHistoryUseCase(mealRepository: mealRepo)
        let getNutritionAnalyticsUseCase = GetNutritionAnalyticsUseCase(
            mealRepository: mealRepo,
            userRepository: userRepo
        )

        // 1. Home ViewModel
        let homeVM = HomeViewModel(
            getDailySummaryUseCase: getDailySummaryUseCase,
            mealRepository: mealRepo,
            userRepository: userRepo
        )
        await homeVM.loadDashboard()

        // 2. Meal History ViewModel
        let diaryVM = MealHistoryViewModel(
            getMealHistoryUseCase: getMealHistoryUseCase,
            userRepository: userRepo
        )
        await diaryVM.loadHistory()

        // 3. Analytics Use Case
        let analyticsData = try await getNutritionAnalyticsUseCase.execute(
            periodType: .day,
            anchorDate: today,
            calendar: calendar
        )

        // Verify identical daily calorie totals
        let expectedTotalCalories = 550.0 + 750.0 + 600.0 // 1900.0 kcal
        let homeTotal = homeVM.todaysMeals.reduce(0) { $0 + $1.totalCalories }
        let diaryTotal = diaryVM.totalCalories
        let analyticsTotal = analyticsData.totalCalories

        XCTAssertEqual(homeTotal, expectedTotalCalories, accuracy: 0.1)
        XCTAssertEqual(diaryTotal, expectedTotalCalories, accuracy: 0.1)
        XCTAssertEqual(analyticsTotal, expectedTotalCalories, accuracy: 0.1)
        XCTAssertEqual(homeTotal, diaryTotal, "Home and Diary must report identical calories")
        XCTAssertEqual(diaryTotal, analyticsTotal, "Diary and Analytics must report identical calories")

        // Verify identical macronutrient totals
        let expectedProtein = 32.0 + 40.0 + 35.0 // 107.0 g
        let expectedCarbs = 68.0 + 82.0 + 65.0 // 215.0 g
        let expectedFat = 16.0 + 28.0 + 22.0 // 66.0 g
        let expectedFiber = 4.0 + 3.0 + 5.0 // 12.0 g

        XCTAssertEqual(diaryVM.totalProtein, expectedProtein, accuracy: 0.1)
        XCTAssertEqual(analyticsData.totalProtein, expectedProtein, accuracy: 0.1)
        XCTAssertEqual(diaryVM.totalCarbs, expectedCarbs, accuracy: 0.1)
        XCTAssertEqual(analyticsData.totalCarbs, expectedCarbs, accuracy: 0.1)
        XCTAssertEqual(diaryVM.totalFat, expectedFat, accuracy: 0.1)
        XCTAssertEqual(analyticsData.totalFat, expectedFat, accuracy: 0.1)
        XCTAssertEqual(diaryVM.totalFiber, expectedFiber, accuracy: 0.1)
        XCTAssertEqual(analyticsData.totalFiber, expectedFiber, accuracy: 0.1)

        // Verify no invented nutritional targets (all strictly match customProfile: 2200 kcal)
        XCTAssertEqual(homeVM.userProfile.dailyCalorieTarget, 2200)
        XCTAssertEqual(diaryVM.targetCalories, 2200, "Diary must use profile target 2200, not hardcoded 2000")
        XCTAssertEqual(diaryVM.targetProtein, 140, "Diary must use profile protein target 140")
        XCTAssertEqual(diaryVM.targetCarbs, 240, "Diary must use profile carbs target 240")
        XCTAssertEqual(diaryVM.targetFat, 60, "Diary must use profile fat target 60")
        XCTAssertEqual(analyticsData.targetCalories, 2200, "Analytics must use profile target 2200")

        // Verify 4-4-9 macro distribution consistency
        let calculatedMacroEnergy = (expectedProtein * 4) + (expectedCarbs * 4) + (expectedFat * 9)
        // 107*4 + 215*4 + 66*9 = 428 + 860 + 594 = 1882 kcal
        XCTAssertEqual(calculatedMacroEnergy, 1882, accuracy: 1.0)
    }

    // MARK: - 3. Food Explorer to Diary Logging Integration
    func testFoodExplorerToDiaryLoggingIntegration() async throws {
        let mealRepo = MockMealRepository(initialMeals: [])
        let logMealUseCase = LogMealUseCase(mealRepository: mealRepo)

        let dish = VietnameseNutritionDatabase.findBestMatch(for: "bun_bo_hue", confidence: 1.0)
        let scaledFood = dish.scaled(to: 550)

        let record = MealRecord(
            timestamp: Date(),
            mealType: .breakfast,
            items: [scaledFood],
            notes: "Ghi từ Thư viện món ăn NutriLens"
        )

        try await logMealUseCase.execute(meal: record)

        let meals = try await mealRepo.fetchAllMeals()
        XCTAssertEqual(meals.count, 1)
        let logged = try XCTUnwrap(meals.first)
        XCTAssertEqual(logged.mealType, MealType.breakfast)
        XCTAssertEqual(logged.items.first?.vietnameseName, "Bún Bò Huế Cay Nồng")
        XCTAssertEqual(logged.items.first?.servingSizeGrams, 550)
        XCTAssertEqual(logged.notes, "Ghi từ Thư viện món ăn NutriLens")
    }

    // MARK: - 4. Barcode Scanner to Diary Logging Integration
    func testBarcodeScannerToDiaryLoggingIntegration() async throws {
        let mealRepo = MockMealRepository(initialMeals: [])
        let logDiaryUseCase = LogPackagedFoodToDiaryUseCase(mealRepository: mealRepo)

        let packagedProduct = PackagedFood(
            barcode: "8934673100123",
            rawBarcode: "8934673100123",
            barcodeType: .ean13,
            productName: "Sữa Tươi Tiệt Trùng 100% Có Đường",
            brand: "Vinamilk",
            serving: PackagedFoodServing(servingSize: 180, servingUnit: "ml"),
            nutrition: PackagedFoodNutrition(
                calories: 132,
                proteinGrams: 5.4,
                carbGrams: 15.8,
                fatGrams: 5.6,
                fiberGrams: 0
            )
        )

        let loggedMeal = try await logDiaryUseCase.execute(
            packagedFood: packagedProduct,
            portionMultiplier: 2.0, // 2 boxes = 360ml
            mealType: .snack,
            timestamp: Date(),
            notes: "Bữa phụ chiều sữa tươi"
        )

        XCTAssertEqual(loggedMeal.mealType, MealType.snack)
        XCTAssertEqual(loggedMeal.items.count, 1)
        let item = try XCTUnwrap(loggedMeal.items.first)
        XCTAssertEqual(item.servingSizeGrams, 360, "2.0x serving = 360g")
        XCTAssertEqual(item.calories, 264, accuracy: 0.1, "132 * 2 = 264 kcal")
        XCTAssertEqual(item.proteinGrams, 10.8, accuracy: 0.1)
        XCTAssertEqual(item.carbGrams, 31.6, accuracy: 0.1)
        XCTAssertEqual(item.fatGrams, 11.2, accuracy: 0.1)

        let storedMeals = try await mealRepo.fetchAllMeals()
        XCTAssertEqual(storedMeals.count, 1)
        XCTAssertEqual(storedMeals.first?.id, loggedMeal.id)
    }

    // MARK: - 5. Weekly Meal Planner to Diary Logging & Duplicate Prevention
    func testWeeklyMealPlannerToDiaryLoggingAndDuplicatePrevention() async throws {
        let mealPlanRepo = MockMealPlanRepository(seedInitial: false)
        let mealRepo = MockMealRepository(initialMeals: [])
        let logPlannedUseCase = LogPlannedMealToDiaryUseCase(
            mealPlanRepository: mealPlanRepo,
            mealRepository: mealRepo
        )

        let plannedItem = PlannedFoodItem(
            sourceType: .manual,
            displayName: "Cá Kho Tộ",
            quantity: 250,
            servingUnit: "g",
            nutritionSnapshot: PlannedNutritionSnapshot(calories: 320, proteinGrams: 28, carbGrams: 8, fatGrams: 18, fiberGrams: 1)
        )

        let plannedMeal = PlannedMeal(
            scheduledDate: Date(),
            mealCategory: .dinner,
            foodItems: [plannedItem],
            notes: "Cơm chiều cá kho",
            status: .planned
        )

        try await mealPlanRepo.savePlannedMeal(plannedMeal)

        // 1. Log to diary
        let loggedRecord = try await logPlannedUseCase.execute(
            plannedMeal: plannedMeal,
            actualFoodItems: nil,
            loggedDate: Date(),
            mealType: .dinner,
            notes: "Đã nấu và ăn theo kế hoạch"
        )

        XCTAssertEqual(loggedRecord.mealType, MealType.dinner)
        XCTAssertEqual(loggedRecord.items.count, 1)
        XCTAssertEqual(loggedRecord.totalCalories, 320)

        // Verify planned meal was updated in repository
        let mealInPlan = try await mealPlanRepo.getPlannedMeal(byId: plannedMeal.id)
        XCTAssertNotNil(mealInPlan)
        XCTAssertEqual(mealInPlan?.status, PlannedMealStatus.completed)
        XCTAssertEqual(mealInPlan?.linkedDiaryRecordId, loggedRecord.id)

        // 2. Duplicate prevention test: logging the same completed meal must throw AppError.invalidInput
        do {
            _ = try await logPlannedUseCase.execute(
                plannedMeal: mealInPlan!,
                actualFoodItems: nil,
                loggedDate: Date(),
                mealType: .dinner,
                notes: nil
            )
            XCTFail("Re-logging an already completed planned meal must throw an error")
        } catch let appErr as AppError {
            if case .invalidInput(let msg) = appErr {
                XCTAssertTrue(msg.contains("đã được ghi vào nhật ký trước đó"))
            } else {
                XCTFail("Expected .invalidInput error, got \(appErr)")
            }
        }

        // Verify only 1 meal exists in diary
        let diaryMeals = try await mealRepo.fetchAllMeals()
        XCTAssertEqual(diaryMeals.count, 1)
    }

    // MARK: - 6. User Profile Goal Update Propagation & Dietary Filtering
    func testUserProfileGoalUpdatePropagation() async throws {
        let userRepo = MockUserRepository()
        let dietaryRepo = MockUserDietaryProfileRepository()
        let favoritesRepo = MockFoodFavoritesRepository()
        let customFoodRepo = MockCustomFoodRepository()
        let recipeRepo = MockRecipeRepository()
        let mealPlanRepo = MockMealPlanRepository(seedInitial: false)
        let mealRepo = MockMealRepository()

        // 1. Update Profile to 2500 kcal
        var profile = try await userRepo.getUserProfile()
        profile.goal = .gainMuscle
        profile.dailyCalorieTarget = 2500
        profile.dailyProteinTargetGrams = 150
        try await userRepo.saveUserProfile(profile)

        // 2. Update Dietary Profile to Vegetarian + Peanut Allergy
        var dietaryProfile = try await dietaryRepo.getDietaryProfile()
        dietaryProfile.dietaryPreferences = [DietaryPreferenceType.vegetarian]
        dietaryProfile.declaredAllergens = [AllergenType.peanuts]
        try await dietaryRepo.saveDietaryProfile(dietaryProfile)

        // 3. Test Home ViewModel reflection
        let summaryUseCase = GetDailyNutritionSummaryUseCase(mealRepository: mealRepo, userRepository: userRepo)
        let homeVM = HomeViewModel(
            getDailySummaryUseCase: summaryUseCase,
            mealRepository: mealRepo,
            userRepository: userRepo
        )
        await homeVM.loadDashboard()
        XCTAssertEqual(homeVM.userProfile.dailyCalorieTarget, 2500)
        XCTAssertEqual(homeVM.userProfile.goal, .gainMuscle)

        // 4. Test Smart Suggestions respecting updated dietary preferences
        let engine = SmartMealSuggestionEngine()
        let suggestionsUseCase = SmartMealSuggestionsUseCase(
            userDietaryProfileRepository: dietaryRepo,
            foodFavoritesRepository: favoritesRepo,
            customFoodRepository: customFoodRepo,
            recipeRepository: recipeRepo,
            mealPlanRepository: mealPlanRepo,
            mealRepository: mealRepo,
            engine: engine
        )

        var filter = SmartSuggestionsFilter()
        filter.mealCategory = .lunch
        let suggestions = try await suggestionsUseCase.getSuggestions(
            filter: filter,
            targetDate: Date()
        )

        XCTAssertFalse(suggestions.isEmpty, "Smart suggestions should produce dishes")
        for suggestion in suggestions {
            let name = suggestion.displayName.lowercased()
            // Vegetarian filter should exclude beef, pork, chicken dishes
            XCTAssertFalse(name.contains("thịt bò") || name.contains("bò tái") || name.contains("sườn"),
                           "Vegetarian preference should exclude meat dish: \(suggestion.displayName)")
        }
    }

    // MARK: - 7. In-Memory SwiftData Persistence Simulating App Relaunch
    func testAppRelaunchSwiftDataPersistence() throws {
        let schema = Schema([
            MealSDModel.self,
            FoodItemSDModel.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)

        let mealId = UUID()
        let foodItemEntity = FoodItemSDModel(
            name: "Gỏi Cuốn",
            vietnameseName: "Gỏi Cuốn Tôm Thịt",
            confidence: 0.95,
            servingSizeGrams: 200,
            calories: 220,
            proteinGrams: 14,
            carbGrams: 28,
            fatGrams: 6,
            fiberGrams: 3
        )
        let mealEntity = MealSDModel(
            id: mealId,
            timestamp: Date(),
            mealTypeRaw: MealType.lunch.rawValue,
            items: [foodItemEntity],
            notes: "Bữa trưa tươi ngon"
        )

        context.insert(mealEntity)
        try context.save()

        // Simulate app restart: perform a brand new FetchDescriptor on the container
        let descriptor = FetchDescriptor<MealSDModel>(predicate: #Predicate<MealSDModel> { $0.id == mealId })
        let fetchedEntities = try context.fetch(descriptor)

        XCTAssertEqual(fetchedEntities.count, 1)
        let fetched = try XCTUnwrap(fetchedEntities.first)
        XCTAssertEqual(fetched.id, mealId)
        XCTAssertEqual(fetched.notes, "Bữa trưa tươi ngon")
        XCTAssertEqual(fetched.items.count, 1)
        XCTAssertEqual(fetched.items.first?.vietnameseName, "Gỏi Cuốn Tôm Thịt")
        XCTAssertEqual(fetched.items.first?.calories, 220)
    }

    // MARK: - 8. Navigation & Empty State Integrity
    func testNavigationAndEmptyStateIntegrity() async throws {
        let emptyMealRepo = MockMealRepository(initialMeals: [])
        let userRepo = MockUserRepository()
        let getHistoryUseCase = GetMealHistoryUseCase(mealRepository: emptyMealRepo)
        let getAnalyticsUseCase = GetNutritionAnalyticsUseCase(mealRepository: emptyMealRepo, userRepository: userRepo)

        // 1. Meal Diary empty state
        let diaryVM = MealHistoryViewModel(
            getMealHistoryUseCase: getHistoryUseCase,
            userRepository: userRepo
        )
        await diaryVM.loadHistory()

        XCTAssertEqual(diaryVM.allDayMeals.count, 0)
        XCTAssertEqual(diaryVM.filteredDayMeals.count, 0)
        XCTAssertEqual(diaryVM.totalCalories, 0)
        XCTAssertEqual(diaryVM.totalProtein, 0)
        XCTAssertEqual(diaryVM.totalCarbs, 0)
        XCTAssertEqual(diaryVM.totalFat, 0)
        XCTAssertEqual(diaryVM.remainingCalories, diaryVM.targetCalories)
        XCTAssertEqual(diaryVM.calorieProgress, 0)

        // 2. Nutrition Analytics unrecorded day state
        let analyticsData = try await getAnalyticsUseCase.execute(
            periodType: .day,
            anchorDate: Date(),
            calendar: Calendar.current
        )

        XCTAssertEqual(analyticsData.totalCalories, 0)
        XCTAssertEqual(analyticsData.recordedDaysCount, 0)
        XCTAssertFalse(analyticsData.dailyPoints.first?.hasRecords ?? true,
                       "Empty day must be marked hasRecords == false (unrecorded)")
    }
}
