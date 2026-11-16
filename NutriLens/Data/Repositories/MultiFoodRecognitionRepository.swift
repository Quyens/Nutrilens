//
//  MultiFoodRecognitionRepository.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Concrete repository orchestrating multi-food object proposal, sub-region classification,
//  and metric evaluation via VisionSaliencyMultiFoodPipeline.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public final class MultiFoodRecognitionRepository: MultiFoodRecognitionRepositoryProtocol, @unchecked Sendable {
    private let pipeline: MultiFoodDetectionPipelineProtocol

    public init(pipeline: MultiFoodDetectionPipelineProtocol = VisionSaliencyMultiFoodPipeline()) {
        self.pipeline = pipeline
    }

    public func recognizeMultiFood(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        try await pipeline.detectAndRecognize(
            imageData: imageData,
            originalImageSize: originalImageSize
        )
    }

    #if canImport(UIKit)
    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        try await pipeline.classifySubRegion(
            from: uiImage,
            normalizedBox: normalizedBox
        )
    }
    #endif
}

