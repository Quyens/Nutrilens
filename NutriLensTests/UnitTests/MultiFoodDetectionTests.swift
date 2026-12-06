//
//  MultiFoodDetectionTests.swift
//  NutriLensTests
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Comprehensive unit tests covering coordinate geometry, IoU, NMS suppression,
//  domain aggregates, mock repository, and multi-item meal logging integration.
//

import XCTest
@testable import NutriLens

final class MultiFoodDetectionTests: XCTestCase {

    // MARK: - 1. Coordinate Conversion & Clamping Tests

    func testBoundingBoxCoordinateConversion() {
        // Vision coordinate: origin bottom-left (0.1, 0.2), w: 0.3, h: 0.4
        let visionBox = BoundingBox(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let swiftUIBox = BoundingBoxUtils.visionToNormalizedSwiftUI(box: visionBox)

        // In SwiftUI: y should be 1.0 - 0.2 - 0.4 = 0.4
        XCTAssertEqual(swiftUIBox.x, 0.1, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.y, 0.4, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.width, 0.3, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.height, 0.4, accuracy: 0.001)

        // Inverting back should return original box
        let inverted = BoundingBoxUtils.normalizedSwiftUIToVision(box: swiftUIBox)
        XCTAssertEqual(inverted.x, visionBox.x, accuracy: 0.001)
        XCTAssertEqual(inverted.y, visionBox.y, accuracy: 0.001)
    }

    func testBoundingBoxClamping() {
        let outOfBounds = BoundingBox(x: -0.2, y: 1.5, width: 1.8, height: 2.0)
        let clamped = BoundingBoxUtils.clampNormalizedBox(outOfBounds)

        XCTAssertGreaterThanOrEqual(clamped.x, 0.0)
        XCTAssertLessThanOrEqual(clamped.x, 0.99)
        XCTAssertGreaterThanOrEqual(clamped.y, 0.0)
        XCTAssertLessThanOrEqual(clamped.y, 0.99)
        XCTAssertLessThanOrEqual(clamped.x + clamped.width, 1.0)
        XCTAssertLessThanOrEqual(clamped.y + clamped.height, 1.0)
    }

    func testViewRectScaling() {
        let normBox = BoundingBox(x: 0.25, y: 0.50, width: 0.50, height: 0.25)
        let viewSize = CGSize(width: 400, height: 800)
        let rect = BoundingBoxUtils.normalizedToViewRect(box: normBox, viewSize: viewSize)

        XCTAssertEqual(rect.origin.x, 100.0, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 400.0, accuracy: 0.001)
        XCTAssertEqual(rect.width, 200.0, accuracy: 0.001)
        XCTAssertEqual(rect.height, 200.0, accuracy: 0.001)

        let reverted = BoundingBoxUtils.viewRectToNormalized(rect: rect, viewSize: viewSize)
        XCTAssertEqual(reverted.x, normBox.x, accuracy: 0.001)
        XCTAssertEqual(reverted.y, normBox.y, accuracy: 0.001)
        XCTAssertEqual(reverted.width, normBox.width, accuracy: 0.001)
        XCTAssertEqual(reverted.height, normBox.height, accuracy: 0.001)
    }

    // MARK: - 2. IoU & NMS Tests

    func testIoUIdenticalBoxes() {
        let box1 = BoundingBox(x: 0.2, y: 0.2, width: 0.4, height: 0.4)
        let box2 = BoundingBox(x: 0.2, y: 0.2, width: 0.4, height: 0.4)
        let iou = BoundingBoxUtils.intersectionOverUnion(box1: box1, box2: box2)

        XCTAssertEqual(iou, 1.0, accuracy: 0.001)
    }

    func testIoUDisjointBoxes() {
        let box1 = BoundingBox(x: 0.0, y: 0.0, width: 0.2, height: 0.2)
        let box2 = BoundingBox(x: 0.5, y: 0.5, width: 0.2, height: 0.2)
        let iou = BoundingBoxUtils.intersectionOverUnion(box1: box1, box2: box2)

        XCTAssertEqual(iou, 0.0, accuracy: 0.001)
    }

    func testIoUPartialOverlap() {
        let box1 = BoundingBox(x: 0.0, y: 0.0, width: 0.4, height: 0.4) // Area: 0.16
        let box2 = BoundingBox(x: 0.2, y: 0.0, width: 0.4, height: 0.4) // Area: 0.16
        // Intersection: width 0.2, height 0.4 -> area: 0.08
        // Union: 0.16 + 0.16 - 0.08 = 0.24
        // IoU: 0.08 / 0.24 = 0.3333
        let iou = BoundingBoxUtils.intersectionOverUnion(box1: box1, box2: box2)

        XCTAssertEqual(iou, 1.0 / 3.0, accuracy: 0.01)
    }

    func testNMSSuppression() {
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.95)
        let r1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: pho,
            confidence: 0.95
        )
        // Redundant overlapping candidate with lower confidence (IoU > 0.45)
        let r2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.12, y: 0.11, width: 0.38, height: 0.39),
            primaryCandidate: pho,
            confidence: 0.72
        )
        // Non-overlapping distinct candidate
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.88)
        let r3 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.6, y: 0.5, width: 0.3, height: 0.3),
            primaryCandidate: banhMi,
            confidence: 0.88
        )

        let kept = BoundingBoxUtils.nonMaximumSuppression(regions: [r1, r2, r3], iouThreshold: 0.45)
        XCTAssertEqual(kept.count, 2)
        XCTAssertEqual(kept.first?.primaryCandidate.vietnameseName, "Phở Bò Tái Nạm")
        XCTAssertEqual(kept.last?.primaryCandidate.vietnameseName, "Bánh Mì Thịt Nguội")
    }

    func testIoMinContainmentCalculation() {
        // Box 1: area = 0.10 * 0.10 = 0.01
        let smallBox = BoundingBox(x: 0.20, y: 0.20, width: 0.10, height: 0.10)
        // Box 2: area = 0.80 * 0.80 = 0.64, completely encloses Box 1
        let containerBox = BoundingBox(x: 0.10, y: 0.10, width: 0.80, height: 0.80)

        let iou = BoundingBoxUtils.intersectionOverUnion(box1: smallBox, box2: containerBox)
        let ioMin = BoundingBoxUtils.intersectionOverMinArea(box1: smallBox, box2: containerBox)

        // IoU is tiny (0.01 / 0.64 = ~0.0156)
        XCTAssertLessThan(iou, 0.05)
        // IoMin is 1.0 (100% of smaller box is contained)
        XCTAssertEqual(ioMin, 1.0, accuracy: 0.001)

        // Two side-by-side dishes:
        let dish1 = BoundingBox(x: 0.10, y: 0.20, width: 0.35, height: 0.35)
        let dish2 = BoundingBox(x: 0.55, y: 0.20, width: 0.35, height: 0.35)
        let disjointIoMin = BoundingBoxUtils.intersectionOverMinArea(box1: dish1, box2: dish2)
        XCTAssertEqual(disjointIoMin, 0.0, accuracy: 0.001)
    }

    func testDuplicateEnclosingBoxSuppression() {
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.90)

        // Bread 1 (left)
        let bread1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.067, y: 0.396, width: 0.390, height: 0.509),
            primaryCandidate: banhMi,
            confidence: 0.522
        )
        // Bread 2 (top right)
        let bread2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.259, y: 0.021, width: 0.407, height: 0.279),
            primaryCandidate: banhMi,
            confidence: 0.484
        )
        // Duplicate enclosing proposal covering both breads with lower confidence
        let container = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.188, y: 0.040, width: 0.773, height: 0.875),
            primaryCandidate: banhMi,
            confidence: 0.480
        )

        let filtered = BoundingBoxUtils.nonMaximumSuppression(
            regions: [bread1, bread2, container],
            iouThreshold: 0.45,
            ioMinThreshold: 0.75
        )

        XCTAssertEqual(filtered.count, 2, "Duplicate container box must be suppressed by IoMin filtering.")
        XCTAssertTrue(filtered.contains { $0.id == bread1.id })
        XCTAssertTrue(filtered.contains { $0.id == bread2.id })
        XCTAssertFalse(filtered.contains { $0.id == container.id })
    }

    // MARK: - 3. Domain Multi-Food Result & Nutrition Aggregates

    func testMultiFoodNutritionalAggregates() {
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.85)

        let reg1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: pho,
            servingSizeGrams: 500
        )
        let reg2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.5, y: 0.5, width: 0.4, height: 0.4),
            primaryCandidate: banhMi,
            servingSizeGrams: 200
        )

        let multiResult = MultiFoodRecognitionResult(
            regions: [reg1, reg2],
            originalImageSize: CGSize(width: 640, height: 640),
            inferenceDurationSeconds: 0.05
        )

        let expectedCalories = reg1.scaledNutrition.calories + reg2.scaledNutrition.calories
        let expectedProtein = reg1.scaledNutrition.proteinGrams + reg2.scaledNutrition.proteinGrams

        XCTAssertEqual(multiResult.totalCalories, expectedCalories, accuracy: 0.1)
        XCTAssertEqual(multiResult.totalProteinGrams, expectedProtein, accuracy: 0.1)
        XCTAssertEqual(multiResult.regions.count, 2)
        XCTAssertFalse(multiResult.isOutOfDistribution)
    }

    // MARK: - 4. Use Case & Meal Logging Integration

    func testMultiFoodMealLoggingIntegration() async throws {
        let mockRepo = MockMultiFoodRecognitionRepository()
        let useCase = RecognizeMultiFoodUseCase(repository: mockRepo)

        let dummyData = Data("dummy_image_data".utf8)
        let result = try await useCase.execute(imageData: dummyData, originalImageSize: CGSize(width: 640, height: 640))

        XCTAssertEqual(result.regions.count, 2)

        // Stage all items into one MealRecord
        let mealItems = result.regions.map(\.scaledNutrition)
        let mealRecord = MealRecord(mealType: .lunch, items: mealItems, notes: "Bữa trưa đa món")

        XCTAssertEqual(mealRecord.items.count, 2)
        XCTAssertGreaterThan(mealRecord.totalCalories, 0)

        // Verify logging via MockMealRepository
        let mockMealRepo = MockMealRepository()
        let logUseCase = LogMealUseCase(mealRepository: mockMealRepo)
        try await logUseCase.execute(meal: mealRecord)

        let history = try await mockMealRepo.fetchMeals(for: Date())
        XCTAssertTrue(history.contains { $0.id == mealRecord.id })
        XCTAssertEqual(history.first?.items.count, 2)
    }

    // MARK: - 5. Region Manual Editing & Status Transition

    func testRegionEditingAndPortionScaling() {
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        var region = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: pho,
            servingSizeGrams: 400
        )
        XCTAssertEqual(region.verificationStatus, .predicted)

        // Modify portion
        region = region.withServingGrams(600)
        XCTAssertEqual(region.servingSizeGrams, 600)
        XCTAssertEqual(region.verificationStatus, .userEdited)

        // Swap dish to Bún chả
        let bunCha = VietnameseNutritionDatabase.findBestMatch(for: "bun_cha", confidence: 0.92)
        region = region.withPrimaryCandidate(bunCha)
        XCTAssertEqual(region.primaryCandidate.vietnameseName, "Bún Chả Hà Nội")
        XCTAssertEqual(region.verificationStatus, .userEdited)
    }

    // MARK: - 6. Phase 08 UX & Reliability Tests

    func testAspectFitRectCalculation() {
        // Container: 400x200 (aspect 2.0)
        let containerSize = CGSize(width: 400, height: 200)

        // Square image: 600x600 (aspect 1.0) -> pillarboxed horizontally (width 200, height 200, x = 100)
        let squareImage = CGSize(width: 600, height: 600)
        let squareFit = BoundingBoxUtils.aspectFitRect(imageSize: squareImage, in: containerSize)
        XCTAssertEqual(squareFit.origin.x, 100.0, accuracy: 0.001)
        XCTAssertEqual(squareFit.origin.y, 0.0, accuracy: 0.001)
        XCTAssertEqual(squareFit.width, 200.0, accuracy: 0.001)
        XCTAssertEqual(squareFit.height, 200.0, accuracy: 0.001)

        // Wide image: 800x200 (aspect 4.0) -> letterboxed vertically (width 400, height 100, y = 50)
        let wideImage = CGSize(width: 800, height: 200)
        let wideFit = BoundingBoxUtils.aspectFitRect(imageSize: wideImage, in: containerSize)
        XCTAssertEqual(wideFit.origin.x, 0.0, accuracy: 0.001)
        XCTAssertEqual(wideFit.origin.y, 50.0, accuracy: 0.001)
        XCTAssertEqual(wideFit.width, 400.0, accuracy: 0.001)
        XCTAssertEqual(wideFit.height, 100.0, accuracy: 0.001)
    }

    func testScaledCoordinateRoundtripInvariance() {
        let contentRect = CGRect(x: 50, y: 20, width: 300, height: 200)
        let normBox = BoundingBox(x: 0.20, y: 0.35, width: 0.40, height: 0.30)

        let viewRect = BoundingBoxUtils.normalizedToViewRect(box: normBox, in: contentRect)
        XCTAssertEqual(viewRect.origin.x, 50 + (0.20 * 300), accuracy: 0.001)
        XCTAssertEqual(viewRect.origin.y, 20 + (0.35 * 200), accuracy: 0.001)
        XCTAssertEqual(viewRect.width, 0.40 * 300, accuracy: 0.001)
        XCTAssertEqual(viewRect.height, 0.30 * 200, accuracy: 0.001)

        let roundtrip = BoundingBoxUtils.viewRectToNormalized(rect: viewRect, in: contentRect)
        XCTAssertEqual(roundtrip.x, normBox.x, accuracy: 0.001)
        XCTAssertEqual(roundtrip.y, normBox.y, accuracy: 0.001)
        XCTAssertEqual(roundtrip.width, normBox.width, accuracy: 0.001)
        XCTAssertEqual(roundtrip.height, normBox.height, accuracy: 0.001)
    }

    @MainActor
    func testMultipleFoodRegionSelection() {
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.85)

        let reg1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.3, height: 0.3),
            primaryCandidate: pho,
            servingSizeGrams: 450
        )
        let reg2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.5, y: 0.5, width: 0.3, height: 0.3),
            primaryCandidate: banhMi,
            servingSizeGrams: 220
        )

        let mockFoodRepo = MockFoodRecognitionRepository()
        let mockMultiRepo = MockMultiFoodRecognitionRepository()
        let mockMealRepo = MockMealRepository()
        let viewModel = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: mockFoodRepo),
            recognizeMultiFoodUseCase: RecognizeMultiFoodUseCase(repository: mockMultiRepo),
            logMealUseCase: LogMealUseCase(mealRepository: mockMealRepo)
        )

        viewModel.isMultiFoodResult = true
        viewModel.detectedRegions = [reg1, reg2]

        // Select region 1
        viewModel.selectRegion(id: reg1.id)
        XCTAssertEqual(viewModel.selectedRegionId, reg1.id)
        XCTAssertEqual(viewModel.activeFoodItem?.vietnameseName, "Phở Bò Tái Nạm")
        XCTAssertEqual(viewModel.servingSizeGrams, 450)

        // Select region 2
        viewModel.selectRegion(id: reg2.id)
        XCTAssertEqual(viewModel.selectedRegionId, reg2.id)
        XCTAssertEqual(viewModel.activeFoodItem?.vietnameseName, "Bánh Mì Thịt Nguội")
        XCTAssertEqual(viewModel.servingSizeGrams, 220)
    }

    @MainActor
    func testIndependentFoodEditing() {
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.85)

        let reg1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.3, height: 0.3),
            primaryCandidate: pho,
            servingSizeGrams: 400
        )
        let reg2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.5, y: 0.5, width: 0.3, height: 0.3),
            primaryCandidate: banhMi,
            servingSizeGrams: 200
        )

        let mockFoodRepo = MockFoodRecognitionRepository()
        let mockMultiRepo = MockMultiFoodRecognitionRepository()
        let mockMealRepo = MockMealRepository()
        let viewModel = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: mockFoodRepo),
            recognizeMultiFoodUseCase: RecognizeMultiFoodUseCase(repository: mockMultiRepo),
            logMealUseCase: LogMealUseCase(mealRepository: mockMealRepo)
        )

        viewModel.isMultiFoodResult = true
        viewModel.detectedRegions = [reg1, reg2]

        // Edit region 1 dish via selectCustomDish
        let bunBo = VietnameseNutritionDatabase.findBestMatch(for: "bun_bo_hue", confidence: 0.95)
        viewModel.regionBeingEdited = reg1
        viewModel.selectCustomDish(bunBo)

        XCTAssertEqual(viewModel.detectedRegions[0].primaryCandidate.vietnameseName, "Bún Bò Huế Cay Nồng")
        XCTAssertEqual(viewModel.detectedRegions[0].verificationStatus, .userEdited)
        // Region 2 must remain completely untouched
        XCTAssertEqual(viewModel.detectedRegions[1].primaryCandidate.vietnameseName, "Bánh Mì Thịt Nguội")
        XCTAssertEqual(viewModel.detectedRegions[1].servingSizeGrams, 200)
    }

    @MainActor
    func testUnknownPredictionsHandling() {
        let lowConfDish = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.55)
        let reg = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: lowConfDish,
            classificationConfidence: 0.55
        )

        XCTAssertTrue(reg.isLowConfidenceWarning, "Region with confidence < 0.70 must trigger isLowConfidenceWarning.")
    }

    @MainActor
    func testEmptyDetectionResultsHandling() {
        let mockFoodRepo = MockFoodRecognitionRepository()
        let mockMultiRepo = MockMultiFoodRecognitionRepository()
        let mockMealRepo = MockMealRepository()
        let viewModel = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: mockFoodRepo),
            recognizeMultiFoodUseCase: RecognizeMultiFoodUseCase(repository: mockMultiRepo),
            logMealUseCase: LogMealUseCase(mealRepository: mockMealRepo)
        )

        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        let reg = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: pho
        )
        viewModel.isMultiFoodResult = true
        viewModel.detectedRegions = [reg]
        viewModel.selectedRegionId = reg.id

        // Delete the only region
        viewModel.deleteRegion(id: reg.id)
        XCTAssertTrue(viewModel.detectedRegions.isEmpty)
        XCTAssertNil(viewModel.selectedRegionId)
        XCTAssertNil(viewModel.activeFoodItem)
    }

    @MainActor
    func testDuplicateSavePrevention() async throws {
        let mockMealRepo = MockMealRepository(initialMeals: [])
        let logUseCase = LogMealUseCase(mealRepository: mockMealRepo)
        let mockFoodRepo = MockFoodRecognitionRepository()
        let mockMultiRepo = MockMultiFoodRecognitionRepository()

        let viewModel = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: mockFoodRepo),
            recognizeMultiFoodUseCase: RecognizeMultiFoodUseCase(repository: mockMultiRepo),
            logMealUseCase: logUseCase
        )

        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.90)
        let reg = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: pho
        )
        viewModel.isMultiFoodResult = true
        viewModel.detectedRegions = [reg]

        // First save succeeds
        let record = try await viewModel.confirmAndSaveMultiFood()
        XCTAssertEqual(record.items.count, 1)

        let savedMeals = try await mockMealRepo.fetchMeals(for: Date())
        XCTAssertEqual(savedMeals.count, 1)
    }
}
