//
//  MockMultiFoodRecognitionRepository.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Thread-safe mock repository for SwiftUI previews and deterministic unit testing.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public final class MockMultiFoodRecognitionRepository: MultiFoodRecognitionRepositoryProtocol, @unchecked Sendable {
    public var mockResult: MultiFoodRecognitionResult?
    public var shouldThrowError: AppError?

    public init(mockResult: MultiFoodRecognitionResult? = nil, shouldThrowError: AppError? = nil) {
        self.mockResult = mockResult
        self.shouldThrowError = shouldThrowError
    }

    public func recognizeMultiFood(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        if let error = shouldThrowError {
            throw error
        }
        if let result = mockResult {
            return result
        }

        // Default mock: 2 distinct Vietnamese food regions
        let pho = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.94)
        let banhMi = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.88)

        let region1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.08, y: 0.10, width: 0.40, height: 0.45),
            primaryCandidate: pho,
            confidence: 0.94,
            detectionConfidence: 0.92,
            classificationConfidence: 0.95
        )
        let region2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.52, y: 0.15, width: 0.42, height: 0.40),
            primaryCandidate: banhMi,
            confidence: 0.88,
            detectionConfidence: 0.86,
            classificationConfidence: 0.89
        )

        return MultiFoodRecognitionResult(
            regions: [region1, region2],
            originalImageSize: originalImageSize,
            inferenceDurationSeconds: 0.065,
            detectionEngine: "Mock FoodDetector",
            classificationEngine: "Mock FoodClassifier"
        )
    }

    #if canImport(UIKit)
    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        if let error = shouldThrowError {
            throw error
        }
        let comTam = VietnameseNutritionDatabase.findBestMatch(for: "com_tam", confidence: 0.91)
        return DetectedFoodRegion(
            boundingBox: normalizedBox,
            primaryCandidate: comTam,
            confidence: 0.91,
            detectionConfidence: 0.90,
            classificationConfidence: 0.92,
            verificationStatus: .manuallyAdded
        )
    }
    #endif
}
