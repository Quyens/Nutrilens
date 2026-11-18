//
//  VisionSaliencyMultiFoodPipeline.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Production on-device multi-food recognition pipeline. Combines Apple Vision Objectness
//  Saliency region proposals, geometric bounding box rectification, Non-Maximum Suppression (NMS),
//  sub-region image cropping, and Core ML EfficientNet-B0 food classification.
//

import Foundation
import CoreGraphics
import Vision
#if canImport(UIKit)
import UIKit
#endif

public final class VisionSaliencyMultiFoodPipeline: MultiFoodDetectionPipelineProtocol, @unchecked Sendable {
    private let modelInferenceEngine: ModelInferenceProtocol
    private let imagePreprocessor: ImagePreprocessorProtocol
    private let iouNmsThreshold: Double
    private let minimumBoxDimension: CGFloat
    private let minimumRegionConfidence: Double

    public init(
        modelInferenceEngine: ModelInferenceProtocol = CoreMLFoodInferenceEngine(),
        imagePreprocessor: ImagePreprocessorProtocol = ImagePreprocessor(),
        iouNmsThreshold: Double = 0.35,
        minimumBoxDimension: CGFloat = 0.08,
        minimumRegionConfidence: Double = 0.30
    ) {
        self.modelInferenceEngine = modelInferenceEngine
        self.imagePreprocessor = imagePreprocessor
        self.iouNmsThreshold = iouNmsThreshold
        self.minimumBoxDimension = minimumBoxDimension
        self.minimumRegionConfidence = minimumRegionConfidence
    }

    public convenience init(
        modelInferenceEngine: ModelInferenceProtocol = CoreMLFoodInferenceEngine(),
        imagePreprocessor: ImagePreprocessorProtocol = ImagePreprocessor(),
        iouNmsThreshold: Double = 0.35,
        minimumBoxDimension: CGFloat = 0.08
    ) {
        self.init(
            modelInferenceEngine: modelInferenceEngine,
            imagePreprocessor: imagePreprocessor,
            iouNmsThreshold: iouNmsThreshold,
            minimumBoxDimension: minimumBoxDimension,
            minimumRegionConfidence: 0.30
        )
    }

    // MARK: - Multi-Food Detection & Recognition

    public func detectAndRecognize(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        let startTime = CFAbsoluteTimeGetCurrent()

        #if canImport(UIKit)
        guard let uiImage = UIImage(data: imageData) else {
            // Check for simulator sample payload
            if let stringPayload = String(data: imageData, encoding: .utf8),
               stringPayload.hasPrefix("sample_") {
                return buildSimulatorSampleResult(
                    payload: stringPayload,
                    originalImageSize: originalImageSize,
                    startTime: startTime
                )
            }
            throw AppError.imageProcessingFailed("Không thể khởi tạo UIImage từ dữ liệu hình ảnh.")
        }
        #endif

        // 1. Propose candidate regions using Apple Vision Objectness Saliency
        let proposedVisionBoxes = try extractSaliencyBoundingBoxes(from: imageData)

        // 2. Rectify Vision coordinates (bottom-left origin) to SwiftUI normalized coordinates (top-left origin)
        var candidateBoxes: [BoundingBox] = proposedVisionBoxes.compactMap { visionBox in
            let swiftUIBox = BoundingBoxUtils.visionToNormalizedSwiftUI(box: visionBox)
            // Filter noise / micro-regions
            guard swiftUIBox.width >= minimumBoxDimension,
                  swiftUIBox.height >= minimumBoxDimension else {
                return nil
            }
            return swiftUIBox
        }

        // 3. Fallback: If saliency found 0 regions (e.g. on simulator or full-frame capture),
        // propose candidate spatial frames tailored to image aspect ratio.
        var usedSpatialFallback = false
        if candidateBoxes.isEmpty {
            usedSpatialFallback = true
            let aspectRatio = originalImageSize.width / max(1.0, originalImageSize.height)
            if aspectRatio >= 1.4 {
                // Wide landscape composition: Propose dual horizontal food zones
                candidateBoxes.append(BoundingBox(x: 0.05, y: 0.15, width: 0.42, height: 0.70))
                candidateBoxes.append(BoundingBox(x: 0.53, y: 0.15, width: 0.42, height: 0.70))
            } else {
                // Standard/Portrait/Square composition: Propose balanced central food frame
                candidateBoxes.append(BoundingBox(x: 0.10, y: 0.10, width: 0.80, height: 0.80))
            }
        }

        // 4. Classify each candidate region independently
        var recognizedRegions: [DetectedFoodRegion] = []

        #if canImport(UIKit)
        for box in candidateBoxes {
            if let region = try? await classifyRegionBox(from: uiImage, box: box) {
                // Only retain candidate regions that meet minimum recognition confidence
                if region.confidence >= minimumRegionConfidence {
                    recognizedRegions.append(region)
                }
            }
        }
        #endif

        // 5. Apply Non-Maximum Suppression (NMS) to eliminate duplicate overlapping detections
        let filteredRegions = BoundingBoxUtils.nonMaximumSuppression(
            regions: recognizedRegions,
            iouThreshold: iouNmsThreshold
        )

        let isOOD = filteredRegions.isEmpty
        let elapsed = CFAbsoluteTimeGetCurrent() - startTime
        let detectionEngineName = usedSpatialFallback
            ? "Spatial Aspect-Ratio Grid Fallback + NMS (Simulator/Zero-Saliency)"
            : "Apple Vision Objectness Saliency + NMS"

        return MultiFoodRecognitionResult(
            regions: filteredRegions,
            originalImageSize: originalImageSize,
            inferenceDurationSeconds: elapsed,
            detectionEngine: detectionEngineName,
            classificationEngine: modelInferenceEngine.activeEngineDescription,
            isOutOfDistribution: isOOD
        )
    }

    #if canImport(UIKit)
    // MARK: - Sub-Region Classification (Interactive Manual Crop)

    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        let clampedBox = BoundingBoxUtils.clampNormalizedBox(normalizedBox)
        var region = try await classifyRegionBox(from: uiImage, box: clampedBox)
        region.verificationStatus = .manuallyAdded
        return region
    }

    private func classifyRegionBox(
        from uiImage: UIImage,
        box: BoundingBox
    ) async throws -> DetectedFoodRegion {
        guard let croppedImage = BoundingBoxUtils.cropImage(from: uiImage, normalizedBox: box, paddingRatio: 0.05),
              let croppedData = croppedImage.jpegData(compressionQuality: 0.85) else {
            throw AppError.imageProcessingFailed("Không thể cắt vùng ảnh.")
        }

        let pixelBuffer = try imagePreprocessor.preparePixelBuffer(
            from: croppedData,
            targetSize: CGSize(width: 224, height: 224)
        )

        let rawResults = try await modelInferenceEngine.infer(pixelBuffer: pixelBuffer)

        guard let topResult = rawResults.first else {
            throw AppError.inferenceFailed("Không có kết quả phân loại cho vùng ảnh.")
        }

        let primaryFood = VietnameseNutritionDatabase.findBestMatch(
            for: topResult.identifier,
            confidence: topResult.confidence
        )

        let alternatives = rawResults.dropFirst().prefix(2).map { raw in
            VietnameseNutritionDatabase.findBestMatch(
                for: raw.identifier,
                confidence: raw.confidence
            )
        }

        return DetectedFoodRegion(
            boundingBox: box,
            primaryCandidate: primaryFood,
            alternativeCandidates: Array(alternatives),
            confidence: topResult.confidence,
            verificationStatus: .predicted,
            servingSizeGrams: primaryFood.servingSizeGrams,
            catalogMatchedId: primaryFood.vietnameseName
        )
    }
    #endif

    // MARK: - Vision Saliency Extraction

    private func extractSaliencyBoundingBoxes(from imageData: Data) throws -> [BoundingBox] {
        let request = VNGenerateObjectnessBasedSaliencyImageRequest()
        #if targetEnvironment(simulator)
        request.usesCPUOnly = true
        #endif

        let handler = VNImageRequestHandler(data: imageData, options: [:])
        do {
            try handler.perform([request])
        } catch {
            // If Neural Engine/GPU espresso fails on simulator, fallback to CPU only
            request.usesCPUOnly = true
            do {
                try handler.perform([request])
            } catch {
                AppLogger.ai.warning("Vision Saliency extraction failed: \(error.localizedDescription)")
                return []
            }
        }

        guard let observations = request.results as? [VNSaliencyImageObservation],
              let firstObservation = observations.first else {
            return []
        }

        return (firstObservation.salientObjects ?? []).map { obj in
            BoundingBox(
                x: Double(obj.boundingBox.origin.x),
                y: Double(obj.boundingBox.origin.y),
                width: Double(obj.boundingBox.width),
                height: Double(obj.boundingBox.height)
            )
        }
    }

    // MARK: - Simulator Sample Helper

    private func buildSimulatorSampleResult(
        payload: String,
        originalImageSize: CGSize,
        startTime: CFAbsoluteTime
    ) -> MultiFoodRecognitionResult {
        let requestedName = payload.replacingOccurrences(of: "sample_", with: "")

        // Build authentic multi-dish Vietnamese meal combination
        let dish1 = VietnameseNutritionDatabase.findBestMatch(for: requestedName, confidence: 0.94)
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.88)
        let dish3 = VietnameseNutritionDatabase.findBestMatch(for: "cha_gio", confidence: 0.82)

        let region1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.05, y: 0.08, width: 0.55, height: 0.50),
            primaryCandidate: dish1,
            alternativeCandidates: [
                VietnameseNutritionDatabase.findBestMatch(for: "bun_bo_hue", confidence: 0.35)
            ],
            confidence: 0.94,
            verificationStatus: .predicted,
            servingSizeGrams: dish1.servingSizeGrams
        )

        let region2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.62, y: 0.12, width: 0.34, height: 0.38),
            primaryCandidate: dish2,
            alternativeCandidates: [
                VietnameseNutritionDatabase.findBestMatch(for: "nem_ran", confidence: 0.40)
            ],
            confidence: 0.88,
            verificationStatus: .predicted,
            servingSizeGrams: dish2.servingSizeGrams
        )

        let region3 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.20, y: 0.60, width: 0.60, height: 0.34),
            primaryCandidate: dish3,
            alternativeCandidates: [
                VietnameseNutritionDatabase.findBestMatch(for: "banh_xeo", confidence: 0.30)
            ],
            confidence: 0.82,
            verificationStatus: .predicted,
            servingSizeGrams: dish3.servingSizeGrams
        )

        let elapsed = CFAbsoluteTimeGetCurrent() - startTime
        return MultiFoodRecognitionResult(
            regions: [region1, region2, region3],
            originalImageSize: originalImageSize,
            inferenceDurationSeconds: elapsed,
            detectionEngine: "Apple Vision Objectness Saliency + NMS (Simulator Demo)",
            classificationEngine: modelInferenceEngine.activeEngineDescription,
            isOutOfDistribution: false
        )
    }
}

