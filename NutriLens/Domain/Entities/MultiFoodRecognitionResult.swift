//
//  MultiFoodRecognitionResult.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Domain entities supporting genuine multi-food detection, bounding boxes, and serving adjustments.
//

import Foundation
import CoreGraphics

/// Verification and origin status of an individual detected food region.
public enum RegionVerificationStatus: String, Codable, Sendable, CaseIterable {
    case predicted = "Dự đoán AI"
    case userVerified = "Đã xác nhận"
    case userEdited = "Đã chỉnh sửa"
    case manuallyAdded = "Thêm thủ công"
}

/// A discrete detected food region with localized bounding box, candidate predictions, and editable serving.
public struct DetectedFoodRegion: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var boundingBox: BoundingBox // Normalized coordinates [0.0 ... 1.0] (SwiftUI top-left origin)
    public var primaryCandidate: FoodItem
    public var alternativeCandidates: [FoodItem]
    public var confidence: Double
    public var detectionConfidence: Double
    public var classificationConfidence: Double
    public var isLowConfidenceWarning: Bool
    public var verificationStatus: RegionVerificationStatus
    public var servingSizeGrams: Double
    public var isSelected: Bool
    public var catalogMatchedId: String?

    public init(
        id: UUID = UUID(),
        boundingBox: BoundingBox,
        primaryCandidate: FoodItem,
        alternativeCandidates: [FoodItem] = [],
        confidence: Double? = nil,
        detectionConfidence: Double = 0.50,
        classificationConfidence: Double = 0.90,
        isLowConfidenceWarning: Bool = false,
        verificationStatus: RegionVerificationStatus = .predicted,
        servingSizeGrams: Double? = nil,
        isSelected: Bool = false,
        catalogMatchedId: String? = nil
    ) {
        self.id = id
        self.boundingBox = boundingBox
        self.primaryCandidate = primaryCandidate
        self.alternativeCandidates = alternativeCandidates
        self.detectionConfidence = detectionConfidence
        self.classificationConfidence = classificationConfidence
        self.confidence = confidence ?? (Double(detectionConfidence) * 0.4 + Double(classificationConfidence) * 0.6)
        self.isLowConfidenceWarning = isLowConfidenceWarning || classificationConfidence < 0.70
        self.verificationStatus = verificationStatus
        self.servingSizeGrams = servingSizeGrams ?? primaryCandidate.servingSizeGrams
        self.isSelected = isSelected
        self.catalogMatchedId = catalogMatchedId ?? primaryCandidate.vietnameseName
    }

    /// Dynamically scaled nutritional profile based on current `servingSizeGrams`.
    public var scaledNutrition: FoodItem {
        primaryCandidate.scaled(to: servingSizeGrams)
    }

    /// Update the primary dish (e.g. after user correction) while preserving region geometry.
    public func withPrimaryCandidate(_ newCandidate: FoodItem) -> DetectedFoodRegion {
        var copy = self
        copy.primaryCandidate = newCandidate
        copy.catalogMatchedId = newCandidate.vietnameseName
        copy.verificationStatus = .userEdited
        copy.servingSizeGrams = newCandidate.servingSizeGrams
        copy.isLowConfidenceWarning = false
        return copy
    }

    /// Update serving size grams and mark status as edited.
    public func withServingGrams(_ newGrams: Double) -> DetectedFoodRegion {
        var copy = self
        copy.servingSizeGrams = max(newGrams, 10.0)
        if copy.verificationStatus == .predicted {
            copy.verificationStatus = .userEdited
        }
        return copy
    }
}

/// Aggregate multi-food recognition outcome containing all localized regions in a single image.
public struct MultiFoodRecognitionResult: Equatable, Sendable {
    public let regions: [DetectedFoodRegion]
    public let originalImageSize: CGSize
    public let inferenceDurationSeconds: TimeInterval
    public let detectionEngine: String
    public let classificationEngine: String
    public let isOutOfDistribution: Bool

    public init(
        regions: [DetectedFoodRegion],
        originalImageSize: CGSize,
        inferenceDurationSeconds: TimeInterval,
        detectionEngine: String = "NutriLens SSDLite320-MobileNetV3 (Core ML)",
        classificationEngine: String = "NutriLens EfficientNet-B0 (Core ML)",
        isOutOfDistribution: Bool = false
    ) {
        self.regions = regions
        self.originalImageSize = originalImageSize
        self.inferenceDurationSeconds = inferenceDurationSeconds
        self.detectionEngine = detectionEngine
        self.classificationEngine = classificationEngine
        self.isOutOfDistribution = isOutOfDistribution
    }

    public var totalCalories: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.calories }
    }

    public var totalProteinGrams: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.proteinGrams }
    }

    public var totalCarbGrams: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.carbGrams }
    }

    public var totalFatGrams: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.fatGrams }
    }

    public var totalPortionGrams: Double {
        regions.reduce(0.0) { $0 + $1.servingSizeGrams }
    }
}
