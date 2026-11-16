//
//  MockMultiFoodRecognitionRepository.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  In-memory mock repository for unit testing and SwiftUI previews.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public final class MockMultiFoodRecognitionRepository: MultiFoodRecognitionRepositoryProtocol, @unchecked Sendable {
    public var mockResult: MultiFoodRecognitionResult?
    public var shouldThrowError: AppError?
    public var classifiedRegionStub: DetectedFoodRegion?

    public init(mockResult: MultiFoodRecognitionResult? = nil) {
        self.mockResult = mockResult
    }

    public func recognizeMultiFood(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        if let err = shouldThrowError {
            throw err
        }
        if let res = mockResult {
            return res
        }

        // Return sensible default multi-food combo (Phở Bò + Gỏi Cuốn)
        let dish1 = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.95)
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.89)

        let region1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.05, y: 0.05, width: 0.50, height: 0.50),
            primaryCandidate: dish1,
            alternativeCandidates: [],
            confidence: 0.95,
            verificationStatus: .predicted,
            servingSizeGrams: 450
        )

        let region2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.60, y: 0.10, width: 0.35, height: 0.40),
            primaryCandidate: dish2,
            alternativeCandidates: [],
            confidence: 0.89,
            verificationStatus: .predicted,
            servingSizeGrams: 150
        )

        return MultiFoodRecognitionResult(
            regions: [region1, region2],
            originalImageSize: originalImageSize,
            inferenceDurationSeconds: 0.045,
            detectionEngine: "Mock Saliency Engine",
            classificationEngine: "Mock Classifier",
            isOutOfDistribution: false
        )
    }

    #if canImport(UIKit)
    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        if let err = shouldThrowError {
            throw err
        }
        if let stub = classifiedRegionStub {
            return stub
        }

        let defaultDish = VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.91)
        return DetectedFoodRegion(
            boundingBox: normalizedBox,
            primaryCandidate: defaultDish,
            alternativeCandidates: [],
            confidence: 0.91,
            verificationStatus: .manuallyAdded,
            servingSizeGrams: defaultDish.servingSizeGrams
        )
    }
    #endif
}

