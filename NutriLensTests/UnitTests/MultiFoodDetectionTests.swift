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
}
