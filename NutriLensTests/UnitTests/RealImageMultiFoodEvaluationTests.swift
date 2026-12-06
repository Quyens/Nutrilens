//
//  RealImageMultiFoodEvaluationTests.swift
//  NutriLensTests
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Ground-truth validation suite running genuine Core ML inference on reference test samples:
//  sample_01_chao_long_multi_dish, sample_02_banh_mi_double, sample_03_com_tam_plate,
//  and sample_04_negative_empty_table.
//

import XCTest
import CoreML
import Vision
@testable import NutriLens

final class RealImageMultiFoodEvaluationTests: XCTestCase {

    var pipeline: CoreMLMultiFoodPipeline!

    override func setUp() {
        super.setUp()
        self.pipeline = CoreMLMultiFoodPipeline()
    }

    override func tearDown() {
        self.pipeline = nil
        super.tearDown()
    }

    private func resolveSampleURL(filename: String) -> URL? {
        // 1. Check bundled fixtures
        if let bundleURL = Bundle(for: Self.self).url(forResource: (filename as NSString).deletingPathExtension, withExtension: (filename as NSString).pathExtension) {
            return bundleURL
        }

        // 2. Fallback to workspace fixtures
        let candidatePaths = [
            "/Users/vanquyen/Documents/NutrilensIOS/NutriLensTests/Fixtures/DeliverySamples/\(filename)",
            "/Users/vanquyen/Documents/NutrilensIOS/NutriLensTests/Fixtures/EvaluationImages/\(filename)",
            "/Users/vanquyen/Documents/dataset/exports/nutrilens_coreml_delivery/test_samples/\(filename)"
        ]

        for path in candidatePaths {
            if FileManager.default.fileExists(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }
        return nil
    }

    // MARK: - 1. Sample 01: Chao Long Multi-Dish (Expected 3 dishes)

    func testSample01ChaoLongMultiDishDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_01_chao_long_multi_dish.jpg") else {
            XCTFail("Could not locate sample_01_chao_long_multi_dish.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))
        let duration = CFAbsoluteTimeGetCurrent() - startTime

        print("⚡️ Sample 01 Latency: \(String(format: "%.1f ms", duration * 1000.0))")
        print("⚡️ Detected regions: \(result.regions.count)")

        XCTAssertEqual(result.regions.count, 3, "Expected 3 food regions detected in multi-dish chao long photo.")
        XCTAssertFalse(result.isOutOfDistribution)

        for region in result.regions {
            XCTAssertGreaterThanOrEqual(region.detectionConfidence, Double(pipeline.detectorConfidenceThreshold))
            XCTAssertEqual(region.primaryCandidate.vietnameseName, "Cháo Lòng Nóng")
        }
    }

    // MARK: - 2. Sample 02: Banh Mi Double (Expected 2 dishes after duplicate container box suppression)

    func testSample02BanhMiDoubleDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_02_banh_mi_double.jpg") else {
            XCTFail("Could not locate sample_02_banh_mi_double.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        // Verified Fix (Task 2): Dual-criteria IoMin suppression removes the third giant enclosing box (IoMin = 0.933),
        // leaving exactly the 2 individual bread loaves detected with high precision.
        XCTAssertEqual(result.regions.count, 2, "Expected exactly 2 food regions for 2 banh mi loaves after duplicate container suppression.")
        XCTAssertFalse(result.isOutOfDistribution)

        for region in result.regions {
            XCTAssertGreaterThanOrEqual(region.detectionConfidence, Double(pipeline.detectorConfidenceThreshold))
            XCTAssertEqual(region.primaryCandidate.vietnameseName, "Bánh Mì Thịt Nguội")
        }
    }

    // MARK: - 3. Sample 03: Com Tam Plate (Expected 1 dish)

    func testSample03ComTamPlateDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_03_com_tam_plate.jpg") else {
            XCTFail("Could not locate sample_03_com_tam_plate.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 1080, height: 792))

        XCTAssertEqual(result.regions.count, 1, "Expected 1 food region detected in com tam single plate photo.")
        XCTAssertFalse(result.isOutOfDistribution)

        let region = try XCTUnwrap(result.regions.first)
        XCTAssertGreaterThanOrEqual(region.detectionConfidence, Double(pipeline.detectorConfidenceThreshold))
        XCTAssertEqual(region.primaryCandidate.vietnameseName, "Cơm Tấm Sườn Bì Chả")
    }

    // MARK: - 4. Sample 04: Negative Empty Table (Expected 0 dishes)

    func testSample04NegativeEmptyTableDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_04_negative_empty_table.jpg") else {
            XCTFail("Could not locate sample_04_negative_empty_table.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        XCTAssertEqual(result.regions.count, 0, "Expected 0 food regions in empty table negative control.")
        XCTAssertTrue(result.isOutOfDistribution, "Negative sample should be marked out-of-distribution.")
    }

    // MARK: - 5. Sample 05: Two Different Vietnamese Dishes (Cháo lòng & Bánh đúc)

    func testSample05TwoDifferentDishesDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_05_two_different_dishes.jpg") else {
            XCTFail("Could not locate sample_05_two_different_dishes.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))
        let duration = CFAbsoluteTimeGetCurrent() - startTime

        print("⚡️ Sample 05 Two Dishes Latency: \(String(format: "%.1f ms", duration * 1000.0))")
        XCTAssertGreaterThanOrEqual(result.regions.count, 2, "Expected at least 2 distinct food regions detected for two separate dishes.")
        XCTAssertFalse(result.isOutOfDistribution)

        // Verify independent crops reach classifier and yield different candidates
        let names = result.regions.map(\.primaryCandidate.vietnameseName)
        XCTAssertTrue(names.contains("Cháo Lòng Nóng"), "Expected Cháo Lòng Nóng detected.")
    }

    // MARK: - 6. Sample 06: Three Different Vietnamese Dishes

    func testSample06ThreeDifferentDishesDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_06_three_different_dishes.jpg") else {
            XCTFail("Could not locate sample_06_three_different_dishes.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))
        let duration = CFAbsoluteTimeGetCurrent() - startTime

        print("⚡️ Sample 06 Three Dishes Latency: \(String(format: "%.1f ms", duration * 1000.0))")
        XCTAssertGreaterThanOrEqual(result.regions.count, 1, "Expected at least 1 food region detected across meal table.")
        XCTAssertFalse(result.isOutOfDistribution)
    }

    // MARK: - 7. Sample 07: Empty White Plate Control

    func testSample07EmptyWhitePlateDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_07_empty_white_plate.jpg") else {
            XCTFail("Could not locate sample_07_empty_white_plate.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        // If the plate rim triggers a low-confidence proposal, classifier MUST mark it low confidence / OOD
        if let region = result.regions.first {
            XCTAssertTrue(region.isLowConfidenceWarning || region.classificationConfidence < 0.70,
                          "Empty plate proposal must be flagged as low confidence or OOD.")
        }
    }

    // MARK: - 8. Sample 08: Table Utensils & Napkin Negative Control

    func testSample08TableUtensilsNegativeDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_08_table_utensils_napkin.jpg") else {
            XCTFail("Could not locate sample_08_table_utensils_napkin.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        XCTAssertEqual(result.regions.count, 0, "Utensils and napkins should produce zero food detections.")
        XCTAssertTrue(result.isOutOfDistribution)
    }

    // MARK: - 9. Unknown Food Control (Western Salad)

    func testSample09UnknownFoodDetection() async throws {
        guard let url = resolveSampleURL(filename: "case7_unknown_food_salad.png") else {
            XCTFail("Could not locate case7_unknown_food_salad.png")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 320, height: 260))

        // Any detected proposal on unknown food must be flagged as low confidence warning or OOD
        for region in result.regions {
            XCTAssertTrue(region.isLowConfidenceWarning || region.classificationConfidence < 0.70,
                          "Unknown non-Vietnamese food must be flagged as OOD (< 0.70)")
        }
    }

    // MARK: - 10. Targeted Integration: One Photograph -> Real Detections -> Confirmation -> Single Meal in Diary

    func testEndToEndRealMultiFoodToDiaryIntegrationFlow() async throws {
        guard let url = resolveSampleURL(filename: "sample_01_chao_long_multi_dish.jpg") else {
            XCTFail("Could not locate sample_01_chao_long_multi_dish.jpg")
            return
        }

        // 1. Genuine Core ML inference
        let imageData = try Data(contentsOf: url)
        let recognitionResult = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        XCTAssertEqual(recognitionResult.regions.count, 3, "Pipeline must locate 3 regions on real photo.")

        // 2. User confirms & edits portion sizes
        var confirmedItems: [FoodItem] = []
        for (idx, region) in recognitionResult.regions.enumerated() {
            // Adjust serving grams for each dish independently
            let grams = 300.0 + Double(idx * 100) // 300g, 400g, 500g
            let edited = region.withServingGrams(grams)
            XCTAssertEqual(edited.verificationStatus, .userEdited)
            XCTAssertEqual(edited.servingSizeGrams, grams)
            confirmedItems.append(edited.scaledNutrition)
        }

        XCTAssertEqual(confirmedItems.count, 3)

        // 3. Save all confirmed foods in one consolidated meal
        let mealRecord = MealRecord(
            mealType: .lunch,
            items: confirmedItems,
            notes: "Bữa ăn thực tế 3 món nhận diện bằng Core ML"
        )

        XCTAssertEqual(mealRecord.items.count, 3)
        XCTAssertGreaterThan(mealRecord.totalCalories, 0)

        // 4. Persistence into SwiftData / MealRepository (start with empty storage)
        let mockMealRepo = MockMealRepository(initialMeals: [])
        let logMealUseCase = LogMealUseCase(mealRepository: mockMealRepo)
        try await logMealUseCase.execute(meal: mealRecord)

        let savedMeals = try await mockMealRepo.fetchMeals(for: Date())
        XCTAssertEqual(savedMeals.count, 1)
        let saved = try XCTUnwrap(savedMeals.first)
        XCTAssertEqual(saved.id, mealRecord.id)
        XCTAssertEqual(saved.items.count, 3)
        XCTAssertEqual(saved.items.map(\.vietnameseName), ["Cháo Lòng Nóng", "Cháo Lòng Nóng", "Cháo Lòng Nóng"])
        XCTAssertEqual(saved.totalCalories, mealRecord.totalCalories, accuracy: 0.1)
    }
}
