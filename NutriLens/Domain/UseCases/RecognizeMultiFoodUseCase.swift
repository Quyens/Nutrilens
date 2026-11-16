//
//  RecognizeMultiFoodUseCase.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Use Case orchestrating multi-food image recognition, candidate verification,
//  and manual sub-region interactive classification.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public protocol RecognizeMultiFoodUseCaseProtocol: Sendable {
    func execute(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult

    #if canImport(UIKit)
    func classifyRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion
    #endif
}

public final class RecognizeMultiFoodUseCase: RecognizeMultiFoodUseCaseProtocol {
    private let repository: MultiFoodRecognitionRepositoryProtocol

    public init(repository: MultiFoodRecognitionRepositoryProtocol) {
        self.repository = repository
    }

    public func execute(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        guard !imageData.isEmpty else {
            throw AppError.invalidInput("Dữ liệu hình ảnh trống.")
        }
        return try await repository.recognizeMultiFood(
            imageData: imageData,
            originalImageSize: originalImageSize
        )
    }

    #if canImport(UIKit)
    public func classifyRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        let clamped = BoundingBoxUtils.clampNormalizedBox(normalizedBox)
        return try await repository.classifySubRegion(
            from: uiImage,
            normalizedBox: clamped
        )
    }
    #endif
}

