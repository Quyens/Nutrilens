//
//  MultiFoodRecognitionRepositoryProtocol.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Repository contract separating multi-food detection domain logic from AI inference infrastructure.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public protocol MultiFoodRecognitionRepositoryProtocol: Sendable {
    /// Executes multi-food object proposal, sub-region classification, and aggregate nutrition computation.
    func recognizeMultiFood(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult

    #if canImport(UIKit)
    /// Classifies an interactive user-drawn or adjusted sub-region.
    func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion
    #endif
}

