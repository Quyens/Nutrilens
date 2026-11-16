//
//  MultiFoodDetectionPipelineProtocol.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Protocol defining the contract for genuine on-device multi-food region proposal,
//  sub-region cropping, neural classification, and bounding box localization.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public protocol MultiFoodDetectionPipelineProtocol: Sendable {
    /// Detects multiple food items within an image, proposing localized bounding boxes
    /// and classifying each region with confidence scores and nutritional profiles.
    func detectAndRecognize(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult

    #if canImport(UIKit)
    /// Classifies an arbitrary sub-region of an image specified by a normalized bounding box (SwiftUI coords).
    /// Used for manual region drawing, region adjustment, and interactive refinement.
    func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion
    #endif
}

