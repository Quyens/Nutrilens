//
//  MultiFoodDetectionTests.swift
//  NutriLensTests
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Unit tests covering geometric bounding box mathematics, Vision <-> SwiftUI coordinate transforms,
//  Intersection-over-Union (IoU), Non-Maximum Suppression (NMS), Multi-Food entity calculations,
//  and multi-item meal cart staging.
//

import XCTest
@testable import NutriLens

final class MultiFoodDetectionTests: XCTestCase {

    // MARK: - 1. Coordinate System Conversion Tests

    func testVisionToSwiftUICoordinates() {
        // Vision origin is bottom-left (y-up). SwiftUI origin is top-left (y-down).
        // A box at x=0.1, y=0.2, w=0.3, h=0.4 in Vision:
        // SwiftUI y = 1.0 - 0.2 - 0.4 = 0.4
        let visionBox = BoundingBox(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let swiftUIBox = BoundingBoxUtils.visionToNormalizedSwiftUI(box: visionBox)

        XCTAssertEqual(swiftUIBox.x, 0.1, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.y, 0.4, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.width, 0.3, accuracy: 0.001)
        XCTAssertEqual(swiftUIBox.height, 0.4, accuracy: 0.001)
    }

    func testCoordinateRoundTrip() {
        let original = BoundingBox(x: 0.15, y: 0.25, width: 0.35, height: 0.45)
        let converted = BoundingBoxUtils.visionToNormalizedSwiftUI(box: original)
        let roundtrip = BoundingBoxUtils.normalizedSwiftUIToVision(box: converted)

        XCTAssertEqual(roundtrip.x, original.x, accuracy: 0.001)
        XCTAssertEqual(roundtrip.y, original.y, accuracy: 0.001)
        XCTAssertEqual(roundtrip.width, original.width, accuracy: 0.001)
        XCTAssertEqual(roundtrip.height, original.height, accuracy: 0.001)
    }

    func testNormalizedToViewRect() {
        let normBox = BoundingBox(x: 0.2, y: 0.1, width: 0.5, height: 0.4)
        let viewSize = CGSize(width: 400, height: 800)
        let viewRect = BoundingBoxUtils.normalizedToViewRect(box: normBox, viewSize: viewSize)

        XCTAssertEqual(viewRect.origin.x, 80.0, accuracy: 0.001)
        XCTAssertEqual(viewRect.origin.y, 80.0, accuracy: 0.001)
        XCTAssertEqual(viewRect.size.width, 200.0, accuracy: 0.001)
        XCTAssertEqual(viewRect.size.height, 320.0, accuracy: 0.001)
    }

    func testViewRectToNormalized() {
        let viewRect = CGRect(x: 80.0, y: 80.0, width: 200.0, height: 320.0)
        let viewSize = CGSize(width: 400, height: 800)
        let normBox = BoundingBoxUtils.viewRectToNormalized(rect: viewRect, viewSize: viewSize)

        XCTAssertEqual(normBox.x, 0.2, accuracy: 0.001)
        XCTAssertEqual(normBox.y, 0.1, accuracy: 0.001)
        XCTAssertEqual(normBox.width, 0.5, accuracy: 0.001)
        XCTAssertEqual(normBox.height, 0.4, accuracy: 0.001)
    }

    func testClampNormalizedBox() {
        let outOfBounds = BoundingBox(x: -0.2, y: 1.5, width: 2.0, height: 0.8)
        let clamped = BoundingBoxUtils.clampNormalizedBox(outOfBounds)

        XCTAssertGreaterThanOrEqual(clamped.x, 0.0)
        XCTAssertLessThanOrEqual(clamped.x + clamped.width, 1.0)
        XCTAssertGreaterThanOrEqual(clamped.y, 0.0)
        XCTAssertLessThanOrEqual(clamped.y + clamped.height, 1.0)
    }

    // MARK: - 2. IoU & Non-Maximum Suppression Tests

    func testIoUNonOverlappingBoxes() {
        let b1 = BoundingBox(x: 0.0, y: 0.0, width: 0.3, height: 0.3)
        let b2 = BoundingBox(x: 0.5, y: 0.5, width: 0.3, height: 0.3)

        let iou = BoundingBoxUtils.intersectionOverUnion(box1: b1, box2: b2)
        XCTAssertEqual(iou, 0.0, accuracy: 0.0001)
    }

    func testIoUIdenticalBoxes() {
        let b1 = BoundingBox(x: 0.2, y: 0.2, width: 0.4, height: 0.4)
        let b2 = BoundingBox(x: 0.2, y: 0.2, width: 0.4, height: 0.4)

        let iou = BoundingBoxUtils.intersectionOverUnion(box1: b1, box2: b2)
        XCTAssertEqual(iou, 1.0, accuracy: 0.0001)
    }

    func testIoUPartialOverlap() {
        // b1: [0, 0] to [2, 2], area = 4
        // b2: [1, 0] to [3, 2], area = 4
        // intersection: [1, 0] to [2, 2], area = 1 * 2 = 2
        // union = 4 + 4 - 2 = 6
        // IoU = 2 / 6 = 0.3333
        let b1 = BoundingBox(x: 0.0, y: 0.0, width: 0.2, height: 0.2)
        let b2 = BoundingBox(x: 0.1, y: 0.0, width: 0.2, height: 0.2)

        let iou = BoundingBoxUtils.intersectionOverUnion(box1: b1, box2: b2)
        XCTAssertEqual(iou, 2.0 / 6.0, accuracy: 0.01)
    }

    func testNonMaximumSuppressionRemovesRedundantBoxes() {
        let dish1 = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.95)
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.70)

        // Two almost identical boxes representing the same bowl of Pho
        let r1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.10, y: 0.10, width: 0.40, height: 0.40),
            primaryCandidate: dish1,
            confidence: 0.95
        )
        let r2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.12, y: 0.11, width: 0.39, height: 0.39),
            primaryCandidate: dish2,
            confidence: 0.70
        )

        let kept = BoundingBoxUtils.nonMaximumSuppression(regions: [r1, r2], iouThreshold: 0.45)
        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(kept.first?.confidence, 0.95)
    }

    func testNonMaximumSuppressionKeepsDistantBoxes() {
        let dish1 = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.92)
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.85)

        // Two distant distinct dishes on the table
        let r1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.05, y: 0.05, width: 0.40, height: 0.40),
            primaryCandidate: dish1,
            confidence: 0.92
        )
        let r2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.55, y: 0.55, width: 0.35, height: 0.35),
            primaryCandidate: dish2,
            confidence: 0.85
        )

        let kept = BoundingBoxUtils.nonMaximumSuppression(regions: [r1, r2], iouThreshold: 0.45)
        XCTAssertEqual(kept.count, 2)
    }

    // MARK: - 3. Domain Entity Calculations & Aggregation Tests

    func testDetectedFoodRegionScaledNutrition() {
        let baseDish = FoodItem(
            name: "Phở Bò",
            vietnameseName: "Phở Bò",
            confidence: 0.95,
            servingSizeGrams: 400,
            calories: 500,
            proteinGrams: 30,
            carbGrams: 60,
            fatGrams: 15,
            fiberGrams: 3
        )

        var region = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.1, y: 0.1, width: 0.4, height: 0.4),
            primaryCandidate: baseDish,
            confidence: 0.95,
            servingSizeGrams: 400
        )

        // Double the portion from 400g to 800g
        region = region.withServingGrams(800)
        XCTAssertEqual(region.servingSizeGrams, 800)
        XCTAssertEqual(region.scaledNutrition.calories, 1000, accuracy: 1.0)
        XCTAssertEqual(region.scaledNutrition.proteinGrams, 60, accuracy: 0.5)
        XCTAssertEqual(region.scaledNutrition.carbGrams, 120, accuracy: 0.5)
        XCTAssertEqual(region.scaledNutrition.fatGrams, 30, accuracy: 0.5)
        XCTAssertEqual(region.verificationStatus, .userEdited)
    }

    func testMultiFoodRecognitionResultTotals() {
        let dish1 = FoodItem(
            name: "Phở Bò",
            vietnameseName: "Phở Bò",
            confidence: 0.95,
            servingSizeGrams: 400,
            calories: 500,
            proteinGrams: 30,
            carbGrams: 60,
            fatGrams: 15,
            fiberGrams: 3
        )
        let dish2 = FoodItem(
            name: "Gỏi Cuốn",
            vietnameseName: "Gỏi Cuốn",
            confidence: 0.90,
            servingSizeGrams: 150,
            calories: 200,
            proteinGrams: 12,
            carbGrams: 28,
            fatGrams: 4,
            fiberGrams: 2
        )

        let r1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.05, y: 0.05, width: 0.4, height: 0.4),
            primaryCandidate: dish1,
            confidence: 0.95,
            servingSizeGrams: 400
        )
        let r2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.55, y: 0.10, width: 0.35, height: 0.35),
            primaryCandidate: dish2,
            confidence: 0.90,
            servingSizeGrams: 150
        )

        let result = MultiFoodRecognitionResult(
            regions: [r1, r2],
            originalImageSize: CGSize(width: 800, height: 600),
            inferenceDurationSeconds: 0.05
        )

        XCTAssertEqual(result.totalCalories, 700, accuracy: 1.0)
        XCTAssertEqual(result.totalProteinGrams, 42, accuracy: 0.5)
        XCTAssertEqual(result.totalCarbGrams, 88, accuracy: 0.5)
        XCTAssertEqual(result.totalFatGrams, 19, accuracy: 0.5)
        XCTAssertEqual(result.totalPortionGrams, 550, accuracy: 0.5)
    }

    // MARK: - 4. ViewModel Management Tests

    @MainActor
    func testFoodRecognitionViewModelMultiFoodManagement() async {
        let mockRepo = MockMultiFoodRecognitionRepository()
        let useCase = RecognizeMultiFoodUseCase(repository: mockRepo)
        let vm = FoodRecognitionViewModel(
            recognizeFoodUseCase: RecognizeFoodUseCase(repository: MockFoodRecognitionRepository()),
            recognizeMultiFoodUseCase: useCase
        )

        // Select sample preset dish
        let sampleDish = VietnameseNutritionDatabase.dishes.first!.toFoodItem(confidence: 0.94)
        await vm.selectSampleDish(sampleDish)

        XCTAssertTrue(vm.isMultiFoodMode)
        XCTAssertEqual(vm.detectedRegions.count, 3)

        let initialId = vm.selectedRegionId
        XCTAssertNotNil(initialId)

        // Update portion of the selected dish
        if let id = initialId {
            vm.updateRegionPortion(id: id, grams: 600)
            let updated = vm.detectedRegions.first { $0.id == id }
            XCTAssertEqual(updated?.servingSizeGrams, 600)
        }

        // Add a manual region
        let newBox = BoundingBox(x: 0.3, y: 0.3, width: 0.3, height: 0.3)
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.90)
        vm.addManualRegion(box: newBox, dish: banhMi)
        XCTAssertEqual(vm.detectedRegions.count, 4)

        // Remove a region
        if let id = initialId {
            vm.removeRegion(id: id)
            XCTAssertEqual(vm.detectedRegions.count, 3)
            XCTAssertNotEqual(vm.selectedRegionId, id)
        }
    }

    // MARK: - 5. Staging Multiple Foods into Meal Cart Tests

    @MainActor
    func testStageMultipleFoodsToLogMealViewModel() {
        let logMealUseCase = LogMealUseCase(mealRepository: MockMealRepository())
        let logMealVM = LogMealViewModel(logMealUseCase: logMealUseCase)
        XCTAssertEqual(logMealVM.stagedItems.count, 0)

        let dish1 = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.95)
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.88)

        logMealVM.stageMultipleFoods([
            (food: dish1, grams: 450),
            (food: dish2, grams: 180)
        ])

        XCTAssertEqual(logMealVM.stagedItems.count, 2)
        XCTAssertEqual(logMealVM.stagedItems[0].vietnameseName, dish1.vietnameseName)
        XCTAssertEqual(logMealVM.stagedItems[0].portionGrams, 450)
        XCTAssertEqual(logMealVM.stagedItems[1].vietnameseName, dish2.vietnameseName)
        XCTAssertEqual(logMealVM.stagedItems[1].portionGrams, 180)

        // Total calories should match both items combined
        let expectedTotalCal = dish1.scaled(to: 450).calories + dish2.scaled(to: 180).calories
        XCTAssertEqual(logMealVM.totalCalories, expectedTotalCal, accuracy: 2.0)
    }
}
