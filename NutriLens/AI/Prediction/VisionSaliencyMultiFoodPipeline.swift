//
//  VisionSaliencyMultiFoodPipeline.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Backwards-compatible adapter routing to CoreMLMultiFoodPipeline (SSDLite320-MobileNetV3).
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public final class VisionSaliencyMultiFoodPipeline: MultiFoodDetectionPipelineProtocol, @unchecked Sendable {
    private let coreMLPipeline: CoreMLMultiFoodPipeline

    public init() {
        self.coreMLPipeline = CoreMLMultiFoodPipeline()
    }

    public init(coreMLPipeline: CoreMLMultiFoodPipeline) {
        self.coreMLPipeline = coreMLPipeline
    }

    public func detectAndRecognize(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        try await coreMLPipeline.detectAndRecognize(imageData: imageData, originalImageSize: originalImageSize)
    }

    #if canImport(UIKit)
    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        try await coreMLPipeline.classifySubRegion(from: uiImage, normalizedBox: normalizedBox)
    }
    #endif
}
