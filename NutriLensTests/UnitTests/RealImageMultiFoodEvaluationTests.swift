//
//  RealImageMultiFoodEvaluationTests.swift
//  NutriLensTests
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.1.
//  Rigorous real-world empirical validation of Apple Vision Objectness Saliency +
//  Core ML EfficientNet-B0 multi-food recognition pipeline across 8 standardized scenarios.
//

import XCTest
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif
@testable import NutriLens

final class RealImageMultiFoodEvaluationTests: XCTestCase {

    private var pipeline: VisionSaliencyMultiFoodPipeline!

    override func setUp() {
        super.setUp()
        // Initialize production pipeline with validated Core ML inference engine
        pipeline = VisionSaliencyMultiFoodPipeline(
            modelInferenceEngine: CoreMLFoodInferenceEngine(minimumConfidence: 0.20),
            iouNmsThreshold: 0.35,
            minimumBoxDimension: 0.08,
            minimumRegionConfidence: 0.30
        )
    }

    override func tearDown() {
        pipeline = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func loadEvaluationImageData(filename: String) -> Data? {
        let possiblePaths = [
            "NutriLensTests/Fixtures/EvaluationImages/\(filename)",
            "../NutriLensTests/Fixtures/EvaluationImages/\(filename)",
            "/Users/vanquyen/Documents/NutrilensIOS/NutriLensTests/Fixtures/EvaluationImages/\(filename)"
        ]
        for path in possiblePaths {
            if let data = try? Data(contentsOf: URL(fileURLWithPath: path)), !data.isEmpty {
                return data
            }
        }
        if let url = Bundle(for: type(of: self)).url(forResource: filename, withExtension: nil),
           let data = try? Data(contentsOf: url), !data.isEmpty {
            return data
        }
        if let url = Bundle.main.url(forResource: filename, withExtension: nil),
           let data = try? Data(contentsOf: url), !data.isEmpty {
            return data
        }
        return nil
    }

    // MARK: - Scenario 1: One Food Item (Single Dish)

    func testScenario1_SingleFood_PhoBo() async throws {
        guard let data = loadEvaluationImageData(filename: "case1_single_food_pho.jpg") else {
            XCTFail("Missing evaluation image: case1_single_food_pho.jpg")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 1200, height: 896)
        )

        XCTAssertFalse(result.isOutOfDistribution, "Authentic bowl of Pho must not be flagged as OOD.")
        XCTAssertEqual(result.regions.count, 1, "Single dish should produce exactly 1 primary region.")

        guard let firstRegion = result.regions.first else {
            XCTFail("Expected 1 detected region")
            return
        }

        XCTAssertEqual(firstRegion.primaryCandidate.vietnameseName, "Phở Bò Tái Nạm", "Primary candidate must be Pho.")
        XCTAssertGreaterThan(firstRegion.confidence, 0.70, "Pho confidence should exceed 70%.")
        XCTAssertLessThan(result.inferenceDurationSeconds, 1.0, "Inference latency should be under 1s.")
    }

    // MARK: - Scenario 2: Two Clearly Separated Foods

    func testScenario2_TwoSeparatedFoods_PhoAndGoiCuon() async throws {
        guard let data = loadEvaluationImageData(filename: "case2_two_separated_foods.jpg") else {
            XCTFail("Missing evaluation image: case2_two_separated_foods.jpg")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 1200, height: 600)
        )

        XCTAssertFalse(result.isOutOfDistribution)
        XCTAssertGreaterThanOrEqual(result.regions.count, 2, "Both separated dishes should produce at least 2 independent regions.")

        let labels = result.regions.map(\.primaryCandidate.vietnameseName)
        XCTAssertTrue(labels.contains("Phở Bò Tái Nạm"), "Result must contain Phở Bò Tái Nạm.")
        XCTAssertTrue(labels.contains("Gỏi Cuốn Tôm Thịt"), "Result must contain Gỏi Cuốn Tôm Thịt.")

        if result.regions.count >= 2 {
            let box1 = result.regions[0].boundingBox
            let box2 = result.regions[1].boundingBox
            let iou = BoundingBoxUtils.intersectionOverUnion(box1: box1, box2: box2)
            XCTAssertLessThan(iou, 0.45, "Separated dishes must have non-overlapping bounding boxes under NMS threshold.")
        }
    }

    // MARK: - Scenario 3: Three or More Foods (Multi-Item Meal Setting)

    func testScenario3_ThreeOrMoreFoods() async throws {
        guard let data = loadEvaluationImageData(filename: "case3_three_plus_foods.jpg") else {
            XCTFail("Missing evaluation image: case3_three_plus_foods.jpg")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 1080, height: 1346)
        )

        XCTAssertFalse(result.isOutOfDistribution)
        XCTAssertGreaterThanOrEqual(result.regions.count, 1, "Multi-dish meal setting should yield candidate regions.")
        for region in result.regions {
            XCTAssertGreaterThanOrEqual(region.confidence, 0.25, "Every accepted region must meet confidence threshold.")
        }
    }

    // MARK: - Scenario 4: Multiple Foods on One Compound Plate (Cơm Tấm)

    func testScenario4_MultipleFoodsOnOnePlate_ComTam() async throws {
        guard let data = loadEvaluationImageData(filename: "case4_multiple_on_one_plate.png") else {
            XCTFail("Missing evaluation image: case4_multiple_on_one_plate.png")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 424, height: 190)
        )

        XCTAssertFalse(result.isOutOfDistribution)
        XCTAssertFalse(result.regions.isEmpty)

        // Saliency clusters compound plate as 1 object, which Core ML recognizes as Cơm Tấm
        let primary = result.regions.first!
        XCTAssertEqual(primary.primaryCandidate.vietnameseName, "Cơm Tấm Sườn Bì Chả")
        XCTAssertGreaterThan(primary.confidence, 0.70)

        #if canImport(UIKit)
        if let uiImg = UIImage(data: data) {
            // Test interactive user crop for manual sub-region isolation
            let manualBox = BoundingBox(x: 0.15, y: 0.10, width: 0.40, height: 0.70)
            let manualRegion = try await pipeline.classifySubRegion(from: uiImg, normalizedBox: manualBox)
            XCTAssertEqual(manualRegion.verificationStatus, .manuallyAdded)
            XCTAssertGreaterThan(manualRegion.confidence, 0.0)
        }
        #endif
    }

    // MARK: - Scenario 5: Overlapping Foods & NMS Suppression

    func testScenario5_OverlappingFoods_BanhCuon() async throws {
        guard let data = loadEvaluationImageData(filename: "case5_overlapping_foods.jpg") else {
            XCTFail("Missing evaluation image: case5_overlapping_foods.jpg")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 751, height: 532)
        )

        XCTAssertFalse(result.isOutOfDistribution)
        XCTAssertFalse(result.regions.isEmpty)
        XCTAssertEqual(result.regions.first?.primaryCandidate.vietnameseName, "Bánh Cuốn Nóng Chả Lụa")
    }

    // MARK: - Scenario 6: Visually Similar Appearances (Bún Bò Huế vs Bún Riêu)

    func testScenario6_VisuallySimilarAppearance_BunBoHueVsBunRieu() async throws {
        guard let dataBoHue = loadEvaluationImageData(filename: "case6a_visually_similar_bun_bo_hue.jpg"),
              let dataRieu = loadEvaluationImageData(filename: "case6b_visually_similar_bun_rieu.jpg") else {
            XCTFail("Missing evaluation images for visually similar dishes.")
            return
        }

        let resBoHue = try await pipeline.detectAndRecognize(
            imageData: dataBoHue,
            originalImageSize: CGSize(width: 800, height: 1066)
        )
        let resRieu = try await pipeline.detectAndRecognize(
            imageData: dataRieu,
            originalImageSize: CGSize(width: 1080, height: 1080)
        )

        XCTAssertEqual(resBoHue.regions.first?.primaryCandidate.vietnameseName, "Bún Bò Huế Cay Nồng",
                       "Model must classify Bun Bo Hue correctly despite visual similarity to Bun Rieu.")
        XCTAssertGreaterThan(resBoHue.regions.first?.confidence ?? 0, 0.70)

        XCTAssertEqual(resRieu.regions.first?.primaryCandidate.vietnameseName, "Bún Riêu Cua Đồng",
                       "Model must classify Bun Rieu correctly.")
        XCTAssertGreaterThan(resRieu.regions.first?.confidence ?? 0, 0.65)
    }

    // MARK: - Scenario 7: Unknown Food Outside 30 Classes (Western Salad)

    func testScenario7_UnknownFoodOutside30Classes() async throws {
        guard let data = loadEvaluationImageData(filename: "case7_unknown_food_salad.png") else {
            XCTFail("Missing evaluation image: case7_unknown_food_salad.png")
            return
        }

        let result = try await pipeline.detectAndRecognize(
            imageData: data,
            originalImageSize: CGSize(width: 320, height: 260)
        )

        // Western salad does not match any of the 30 Vietnamese classes with high confidence
        // It must be flagged as out-of-distribution (OOD)
        XCTAssertTrue(result.isOutOfDistribution, "Unknown non-Vietnamese salad must be flagged as OOD.")
        XCTAssertTrue(result.regions.isEmpty, "OOD image must have 0 accepted regions.")
    }

    // MARK: - Scenario 8: Non-Food Objects (Wallpaper & Water Glass)

    func testScenario8_NonFoodObjects() async throws {
        guard let dataWallpaper = loadEvaluationImageData(filename: "case8a_non_food_wallpaper.png"),
              let dataWater = loadEvaluationImageData(filename: "case8b_non_food_water_glass.png") else {
            XCTFail("Missing evaluation images for non-food objects.")
            return
        }

        let resWallpaper = try await pipeline.detectAndRecognize(
            imageData: dataWallpaper,
            originalImageSize: CGSize(width: 472, height: 1024)
        )
        XCTAssertTrue(resWallpaper.isOutOfDistribution, "Wallpaper must produce 0 regions and be flagged as OOD.")
        XCTAssertTrue(resWallpaper.regions.isEmpty)

        let resWater = try await pipeline.detectAndRecognize(
            imageData: dataWater,
            originalImageSize: CGSize(width: 70, height: 100)
        )
        XCTAssertTrue(resWater.isOutOfDistribution, "Water glass must be flagged as OOD.")
        XCTAssertTrue(resWater.regions.isEmpty)
    }
}
