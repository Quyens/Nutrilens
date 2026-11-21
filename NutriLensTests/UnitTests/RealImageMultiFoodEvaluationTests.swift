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
            XCTAssertGreaterThanOrEqual(region.detectionConfidence, 0.48)
            XCTAssertEqual(region.primaryCandidate.vietnameseName, "Cháo Lòng Nóng")
        }
    }

    // MARK: - 2. Sample 02: Banh Mi Double (Expected 3 dishes)

    func testSample02BanhMiDoubleDetection() async throws {
        guard let url = resolveSampleURL(filename: "sample_02_banh_mi_double.jpg") else {
            XCTFail("Could not locate sample_02_banh_mi_double.jpg")
            return
        }

        let imageData = try Data(contentsOf: url)
        let result = try await pipeline.detectAndRecognize(imageData: imageData, originalImageSize: CGSize(width: 640, height: 640))

        XCTAssertEqual(result.regions.count, 3, "Expected 3 food regions detected in banh mi double photo.")
        XCTAssertFalse(result.isOutOfDistribution)

        for region in result.regions {
            XCTAssertGreaterThanOrEqual(region.detectionConfidence, 0.48)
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
        XCTAssertGreaterThanOrEqual(region.detectionConfidence, 0.48)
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
}
