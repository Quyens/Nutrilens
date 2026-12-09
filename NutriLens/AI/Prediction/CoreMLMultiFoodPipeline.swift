//
//  CoreMLMultiFoodPipeline.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Production reference implementation chaining FoodDetector (SSDLite320-MobileNetV3)
//  and FoodClassifier (EfficientNet-B0) on Apple Silicon Neural Engine (iOS 16+).
//

import Foundation
import CoreGraphics
import CoreML
import Vision
#if canImport(UIKit)
import UIKit
#endif

// MARK: - SSDLite Anchor Decoder

public struct SSDLiteAnchorDecoder: Sendable {
    public let anchors: [Float] // Count: 3234 * 4 values (x1, y1, x2, y2 in 320x320 space)
    public let numAnchors = 3234
    public let boxCoderWeights: [Float] = [10.0, 10.0, 5.0, 5.0]

    public init(anchorsBinaryURL: URL) throws {
        let data = try Data(contentsOf: anchorsBinaryURL)
        let count = data.count / MemoryLayout<Float>.size
        guard count == 3234 * 4 else {
            throw AppError.inferenceFailed("Invalid anchors binary size. Expected 51744 bytes, got \(data.count)")
        }
        self.anchors = data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    }

    public init(anchors: [Float]) {
        self.anchors = anchors
    }

    private static func extractFloatArray(from array: MLMultiArray) -> [Float] {
        let count = array.count
        switch array.dataType {
        case .float16:
            #if arch(arm64)
            let ptr = array.dataPointer.bindMemory(to: Float16.self, capacity: count)
            return (0..<count).map { Float(ptr[$0]) }
            #else
            return (0..<count).map { array[$0].floatValue }
            #endif
        case .float32:
            let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: count)
            return Array(UnsafeBufferPointer(start: ptr, count: count))
        case .double:
            let ptr = array.dataPointer.bindMemory(to: Double.self, capacity: count)
            return (0..<count).map { Float(ptr[$0]) }
        default:
            return (0..<count).map { array[$0].floatValue }
        }
    }

    /// Decodes raw MobileNetV3 regression deltas and confidence scores into filtered boxes in target image pixel coordinates
    public func decodeBoxes(
        rawBoxes: MLMultiArray,
        rawScores: MLMultiArray,
        confidenceThreshold: Float = 0.48,
        nmsIoUThreshold: Float = 0.45,
        nmsIoMinThreshold: Float = 0.75,
        targetWidth: CGFloat,
        targetHeight: CGFloat
    ) -> [(rect: CGRect, score: Float)] {
        let boxValues = Self.extractFloatArray(from: rawBoxes)
        let scoreValues = Self.extractFloatArray(from: rawScores)

        var candidateBoxes: [CGRect] = []
        var candidateScores: [Float] = []

        for i in 0..<numAnchors {
            let foodScore = scoreValues[i * 2 + 1]
            guard foodScore >= confidenceThreshold else { continue }

            let ax1 = anchors[i * 4 + 0]
            let ay1 = anchors[i * 4 + 1]
            let ax2 = anchors[i * 4 + 2]
            let ay2 = anchors[i * 4 + 3]

            let aw = ax2 - ax1
            let ah = ay2 - ay1
            let acx = ax1 + aw * 0.5
            let acy = ay1 + ah * 0.5

            let dx = boxValues[i * 4 + 0] / boxCoderWeights[0]
            let dy = boxValues[i * 4 + 1] / boxCoderWeights[1]
            let dw = boxValues[i * 4 + 2] / boxCoderWeights[2]
            let dh = boxValues[i * 4 + 3] / boxCoderWeights[3]

            let cx = acx + dx * aw
            let cy = acy + dy * ah
            let w = aw * exp(dw)
            let h = ah * exp(dh)

            let x1 = max(0.0, cx - w * 0.5)
            let y1 = max(0.0, cy - h * 0.5)
            let x2 = min(320.0, cx + w * 0.5)
            let y2 = min(320.0, cy + h * 0.5)

            guard x2 > x1 && y2 > y1 else { continue }

            let scaleX = targetWidth / 320.0
            let scaleY = targetHeight / 320.0

            let rect = CGRect(
                x: CGFloat(x1) * scaleX,
                y: CGFloat(y1) * scaleY,
                width: CGFloat(x2 - x1) * scaleX,
                height: CGFloat(y2 - y1) * scaleY
            )

            candidateBoxes.append(rect)
            candidateScores.append(foodScore)
        }

        return applyNMS(
            boxes: candidateBoxes,
            scores: candidateScores,
            iouThreshold: nmsIoUThreshold,
            ioMinThreshold: nmsIoMinThreshold
        )
    }

    public func applyNMS(
        boxes: [CGRect],
        scores: [Float],
        iouThreshold: Float,
        ioMinThreshold: Float = 0.75
    ) -> [(rect: CGRect, score: Float)] {
        guard !boxes.isEmpty else { return [] }

        var indices = Array(0..<boxes.count)
        indices.sort { scores[$0] > scores[$1] }

        var selected: [(rect: CGRect, score: Float)] = []
        var suppressed = Set<Int>()

        for i in indices {
            if suppressed.contains(i) { continue }
            selected.append((boxes[i], scores[i]))

            let a_i = boxes[i].width * boxes[i].height

            for j in indices where j != i && !suppressed.contains(j) {
                let inter = boxes[i].intersection(boxes[j])
                let interArea = inter.isNull ? 0.0 : inter.width * inter.height
                guard interArea > 0 else { continue }

                let a_j = boxes[j].width * boxes[j].height
                let unionArea = a_i + a_j - interArea
                let iou = unionArea > 0 ? Float(interArea / unionArea) : 0.0
                let minArea = min(a_i, a_j)
                let ioMin = minArea > 0 ? Float(interArea / minArea) : 0.0

                if iou >= iouThreshold || ioMin >= ioMinThreshold {
                    suppressed.insert(j)
                }
            }
        }
        return selected
    }
}

// MARK: - CoreML Multi-Food Pipeline

public final class CoreMLMultiFoodPipeline: MultiFoodDetectionPipelineProtocol, @unchecked Sendable {
    private var detectorModel: MLModel?
    private var vnDetectorModel: VNCoreMLModel?
    private var classifierModel: MLModel?
    private var vnClassifierModel: VNCoreMLModel?
    private var anchorDecoder: SSDLiteAnchorDecoder?

    public var detectorConfidenceThreshold: Float = 0.40
    public var nmsIoUThreshold: Float = 0.45
    public var nmsIoMinThreshold: Float = 0.75
    public var cropSafetyPaddingRatio: CGFloat = 0.08
    public static let tiledSAHIUserDefaultsKey = "tiledSAHIEnabled"

    public var oodWarningThreshold: Float = 0.70
    public var enableTiledSAHI: Bool = true
    public var tileConfidenceThreshold: Float = 0.60

    public init() {
        setupModels()
    }

    public init(detectorURL: URL, classifierURL: URL, anchorsBinaryURL: URL) throws {
        let config = MLModelConfiguration()
        config.computeUnits = .all

        let det = try MLModel(contentsOf: detectorURL, configuration: config)
        self.detectorModel = det
        self.vnDetectorModel = try VNCoreMLModel(for: det)

        let cls = try MLModel(contentsOf: classifierURL, configuration: config)
        self.classifierModel = cls
        self.vnClassifierModel = try VNCoreMLModel(for: cls)

        self.anchorDecoder = try SSDLiteAnchorDecoder(anchorsBinaryURL: anchorsBinaryURL)
    }

    private func setupModels() {
        let config = MLModelConfiguration()
        config.computeUnits = .all

        // 1. Locate FoodDetector.mlmodelc
        var detURL = Bundle.main.url(forResource: "FoodDetector", withExtension: "mlmodelc")
        if detURL == nil {
            let possiblePaths = [
                "/Users/vanquyen/Documents/NutrilensIOS/NutriLens/AI/Models/FoodDetector.mlmodelc",
                "/Users/vanquyen/Documents/dataset/exports/nutrilens_coreml_delivery/FoodDetector.mlmodelc"
            ]
            for path in possiblePaths {
                if FileManager.default.fileExists(atPath: path) {
                    detURL = URL(fileURLWithPath: path)
                    break
                }
            }
        }

        if let detURL, let model = try? MLModel(contentsOf: detURL, configuration: config) {
            self.detectorModel = model
            self.vnDetectorModel = try? VNCoreMLModel(for: model)
        }

        // 2. Locate anchors_3234.bin
        var anchorsURL = Bundle.main.url(forResource: "anchors_3234", withExtension: "bin")
        if anchorsURL == nil {
            let possiblePaths = [
                "/Users/vanquyen/Documents/NutrilensIOS/NutriLens/AI/Models/anchors_3234.bin",
                "/Users/vanquyen/Documents/dataset/exports/nutrilens_coreml_delivery/anchors_3234.bin"
            ]
            for path in possiblePaths {
                if FileManager.default.fileExists(atPath: path) {
                    anchorsURL = URL(fileURLWithPath: path)
                    break
                }
            }
        }

        if let anchorsURL {
            self.anchorDecoder = try? SSDLiteAnchorDecoder(anchorsBinaryURL: anchorsURL)
        }

        // 3. Locate FoodClassifier.mlmodelc
        var clsURL = Bundle.main.url(forResource: "FoodClassifier", withExtension: "mlmodelc")
        if clsURL == nil {
            let possiblePaths = [
                "/Users/vanquyen/Documents/NutrilensIOS/NutriLens/AI/Models/FoodClassifier.mlmodelc"
            ]
            for path in possiblePaths {
                if FileManager.default.fileExists(atPath: path) {
                    clsURL = URL(fileURLWithPath: path)
                    break
                }
            }
        }

        if let clsURL, let model = try? MLModel(contentsOf: clsURL, configuration: config) {
            self.classifierModel = model
            self.vnClassifierModel = try? VNCoreMLModel(for: model)
        }
    }

    public func detectAndRecognize(
        imageData: Data,
        originalImageSize: CGSize
    ) async throws -> MultiFoodRecognitionResult {
        let startTime = CFAbsoluteTimeGetCurrent()

        #if canImport(UIKit)
        guard let uiImage = UIImage(data: imageData), let cgImage = uiImage.cgImage else {
            throw AppError.invalidInput("Không thể giải mã hình ảnh từ dữ liệu nhị phân.")
        }
        #else
        guard let dataProvider = CGDataProvider(data: imageData as CFData),
              let cgImage = CGImage(jpegDataProviderSource: dataProvider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) ??
                            CGImage(pngDataProviderSource: dataProvider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw AppError.invalidInput("Không thể giải mã hình ảnh.")
        }
        #endif

        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)

        // Stage 1: Detector proposal
        guard let vnDet = vnDetectorModel, let decoder = anchorDecoder else {
            // If detector model or anchors missing, fallback gracefully
            AppLogger.ai.warning("⚠️ FoodDetector or anchors missing. Using full image classification fallback.")
            let (topClass, clsConf, isOOD, altItems) = try await classifyRegion(cgImage: cgImage)
            let matched = VietnameseNutritionDatabase.findBestMatch(for: topClass, confidence: Double(clsConf))
            let region = DetectedFoodRegion(
                boundingBox: BoundingBox(x: 0.05, y: 0.05, width: 0.90, height: 0.90),
                primaryCandidate: matched,
                alternativeCandidates: altItems,
                confidence: Double(clsConf),
                detectionConfidence: 0.50,
                classificationConfidence: Double(clsConf),
                isLowConfidenceWarning: isOOD
            )
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            return MultiFoodRecognitionResult(
                regions: [region],
                originalImageSize: CGSize(width: width, height: height),
                inferenceDurationSeconds: duration,
                detectionEngine: "Full Image Fallback",
                classificationEngine: "NutriLens EfficientNet-B0 (Core ML)",
                isOutOfDistribution: isOOD
            )
        }

        var candidates = try runSingleDetectorPass(
            cgImage: cgImage,
            vnDet: vnDet,
            decoder: decoder,
            confidenceThreshold: detectorConfidenceThreshold,
            targetWidth: width,
            targetHeight: height
        )

        let userSAHIPreference = UserDefaults.standard.object(forKey: Self.tiledSAHIUserDefaultsKey) as? Bool ?? true
        if enableTiledSAHI && userSAHIPreference {
            let tileCandidates = try runMissedOnlySAHI(
                cgImage: cgImage,
                fullCandidates: candidates,
                vnDet: vnDet,
                decoder: decoder,
                width: width,
                height: height
            )
            candidates.append(contentsOf: tileCandidates)
        }

        // Handle empty detection (0 regions)
        if candidates.isEmpty {
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            return MultiFoodRecognitionResult(
                regions: [],
                originalImageSize: CGSize(width: width, height: height),
                inferenceDurationSeconds: duration,
                detectionEngine: "NutriLens SSDLite320-MobileNetV3 (Core ML)",
                classificationEngine: "NutriLens EfficientNet-B0 (Core ML)",
                isOutOfDistribution: true
            )
        }

        // Stage 2: Independent Crop Classification
        var regions: [DetectedFoodRegion] = []

        for candidate in candidates {
            let padW = candidate.rect.width * cropSafetyPaddingRatio
            let padH = candidate.rect.height * cropSafetyPaddingRatio

            let cropRect = CGRect(
                x: max(0, candidate.rect.origin.x - padW),
                y: max(0, candidate.rect.origin.y - padH),
                width: min(width - candidate.rect.origin.x + padW, candidate.rect.width + 2 * padW),
                height: min(height - candidate.rect.origin.y + padH, candidate.rect.height + 2 * padH)
            )

            guard let crop = cgImage.cropping(to: cropRect) else { continue }

            let (topClass, clsConf, isOOD, altItems) = try await classifyRegion(cgImage: crop)
            var matched = VietnameseNutritionDatabase.findBestMatch(for: topClass, confidence: Double(clsConf))
            var finalClsConf = Double(clsConf)
            var finalIsOOD = isOOD

            // Hybrid Cloud OOD Fallback (V2.0): when Core ML is uncertain (< 0.70) and user enabled Cloud AI
            #if canImport(UIKit)
            let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            if isOOD,
               !isRunningUnitTests,
               NutriLensAPIClient.shared.isCloudOODFallbackEnabled,
               let cropJPEG = UIImage(cgImage: crop).jpegData(compressionQuality: 0.72),
               let cloudEst = await NutriLensAPIClient.shared.recognizeOODDish(jpegData: cropJPEG, hintLabel: topClass) {
                matched = FoodItem(
                    name: cloudEst.dishName,
                    vietnameseName: cloudEst.dishName,
                    confidence: cloudEst.confidence,
                    servingSizeGrams: cloudEst.portionGrams,
                    calories: cloudEst.calories,
                    proteinGrams: cloudEst.proteinGrams,
                    carbGrams: cloudEst.carbGrams,
                    fatGrams: cloudEst.fatGrams,
                    fiberGrams: 2.0
                )
                finalClsConf = cloudEst.confidence
                finalIsOOD = false
            }
            #endif

            // Normalized coordinates in SwiftUI space (top-left origin [0, 1])
            let normBox = BoundingBox(
                x: Double(candidate.rect.origin.x / width),
                y: Double(candidate.rect.origin.y / height),
                width: Double(candidate.rect.width / width),
                height: Double(candidate.rect.height / height)
            )

            let region = DetectedFoodRegion(
                boundingBox: BoundingBoxUtils.clampNormalizedBox(normBox),
                primaryCandidate: matched,
                alternativeCandidates: altItems,
                confidence: Double(candidate.score) * 0.4 + finalClsConf * 0.6,
                detectionConfidence: Double(candidate.score),
                classificationConfidence: finalClsConf,
                isLowConfidenceWarning: finalIsOOD
            )
            regions.append(region)
        }

        let duration = CFAbsoluteTimeGetCurrent() - startTime
        return MultiFoodRecognitionResult(
            regions: regions,
            originalImageSize: CGSize(width: width, height: height),
            inferenceDurationSeconds: duration,
            detectionEngine: "NutriLens SSDLite320-MobileNetV3 (Core ML)",
            classificationEngine: "NutriLens EfficientNet-B0 (Core ML)",
            isOutOfDistribution: regions.isEmpty
        )
    }

    #if canImport(UIKit)
    public func classifySubRegion(
        from uiImage: UIImage,
        normalizedBox: BoundingBox
    ) async throws -> DetectedFoodRegion {
        guard let cropped = BoundingBoxUtils.cropImage(from: uiImage, normalizedBox: normalizedBox, paddingRatio: cropSafetyPaddingRatio),
              let cgImage = cropped.cgImage else {
            throw AppError.invalidInput("Không thể cắt vùng ảnh.")
        }

        let (topClass, clsConf, isOOD, altItems) = try await classifyRegion(cgImage: cgImage)
        let matched = VietnameseNutritionDatabase.findBestMatch(for: topClass, confidence: Double(clsConf))

        return DetectedFoodRegion(
            boundingBox: BoundingBoxUtils.clampNormalizedBox(normalizedBox),
            primaryCandidate: matched,
            alternativeCandidates: altItems,
            confidence: Double(clsConf),
            detectionConfidence: 0.85,
            classificationConfidence: Double(clsConf),
            isLowConfidenceWarning: isOOD,
            verificationStatus: .manuallyAdded
        )
    }
    #endif

    private func classifyRegion(cgImage: CGImage) async throws -> (String, Float, Bool, [FoodItem]) {
        if let vnCls = vnClassifierModel {
            return try await withCheckedThrowingContinuation { continuation in
                let request = VNCoreMLRequest(model: vnCls) { req, error in
                    if let error = error {
                        continuation.resume(throwing: AppError.inferenceFailed("Lỗi phân loại món: \(error.localizedDescription)"))
                        return
                    }

                    guard let results = req.results as? [VNClassificationObservation], let topResult = results.first else {
                        continuation.resume(returning: ("unknown", 0.0, true, []))
                        return
                    }

                    let topClass = topResult.identifier
                    let topConf = topResult.confidence
                    let isOOD = topConf < self.oodWarningThreshold

                    var altItems: [FoodItem] = []
                    for obs in results.dropFirst().prefix(3) {
                        let item = VietnameseNutritionDatabase.findBestMatch(for: obs.identifier, confidence: Double(obs.confidence))
                        altItems.append(item)
                    }

                    continuation.resume(returning: (topClass, topConf, isOOD, altItems))
                }
                request.imageCropAndScaleOption = .centerCrop

                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: AppError.inferenceFailed("Thực thi Vision phân loại thất bại: \(error.localizedDescription)"))
                }
            }
        }

        // Apple Vision Built-in Fallback
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNClassifyImageRequest { req, error in
                if let error = error {
                    continuation.resume(throwing: AppError.inferenceFailed("Vision fallback thất bại: \(error.localizedDescription)"))
                    return
                }

                guard let observations = req.results as? [VNClassificationObservation], let top = observations.first else {
                    continuation.resume(returning: ("unknown", 0.0, true, []))
                    return
                }

                let slug = top.identifier
                let conf = top.confidence
                let isOOD = conf < self.oodWarningThreshold

                var altItems: [FoodItem] = []
                for obs in observations.dropFirst().prefix(2) {
                    let item = VietnameseNutritionDatabase.findBestMatch(for: obs.identifier, confidence: Double(obs.confidence))
                    altItems.append(item)
                }

                continuation.resume(returning: (slug, conf, isOOD, altItems))
            }
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: AppError.inferenceFailed("Vision fallback thất bại: \(error.localizedDescription)"))
            }
        }
    }

    private func runSingleDetectorPass(
        cgImage: CGImage,
        vnDet: VNCoreMLModel,
        decoder: SSDLiteAnchorDecoder,
        confidenceThreshold: Float,
        targetWidth: CGFloat,
        targetHeight: CGFloat
    ) throws -> [(rect: CGRect, score: Float)] {
        var rawBoxes: MLMultiArray?
        var rawScores: MLMultiArray?

        let detRequest = VNCoreMLRequest(model: vnDet) { req, _ in
            if let results = req.results as? [VNCoreMLFeatureValueObservation] {
                for obs in results {
                    if obs.featureName == "boxes" {
                        rawBoxes = obs.featureValue.multiArrayValue
                    } else if obs.featureName == "scores" {
                        rawScores = obs.featureValue.multiArrayValue
                    }
                }
            }
        }
        detRequest.imageCropAndScaleOption = .scaleFill

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([detRequest])

        guard let boxes = rawBoxes, let scores = rawScores else {
            throw AppError.inferenceFailed("Không trích xuất được tensor kết quả từ FoodDetector.")
        }

        return decoder.decodeBoxes(
            rawBoxes: boxes,
            rawScores: scores,
            confidenceThreshold: confidenceThreshold,
            nmsIoUThreshold: nmsIoUThreshold,
            nmsIoMinThreshold: nmsIoMinThreshold,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        )
    }

    /// Runs a 2x2 overlapping tiled pass (SAHI) to recover smaller dishes missed in the full-image pass.
    private func runMissedOnlySAHI(
        cgImage: CGImage,
        fullCandidates: [(rect: CGRect, score: Float)],
        vnDet: VNCoreMLModel,
        decoder: SSDLiteAnchorDecoder,
        width: CGFloat,
        height: CGFloat
    ) throws -> [(rect: CGRect, score: Float)] {
        let tw = (width * 0.62).rounded(.down)
        let th = (height * 0.62).rounded(.down)
        guard tw >= 64, th >= 64 else { return [] }

        let tileRects = [
            CGRect(x: 0, y: 0, width: tw, height: th),
            CGRect(x: width - tw, y: 0, width: tw, height: th),
            CGRect(x: 0, y: height - th, width: tw, height: th),
            CGRect(x: width - tw, y: height - th, width: tw, height: th)
        ]

        var extraCandidates: [(rect: CGRect, score: Float)] = []
        for tileRect in tileRects {
            guard let tileImage = cgImage.cropping(to: tileRect) else { continue }
            let tileDets = try runSingleDetectorPass(
                cgImage: tileImage,
                vnDet: vnDet,
                decoder: decoder,
                confidenceThreshold: tileConfidenceThreshold,
                targetWidth: tileRect.width,
                targetHeight: tileRect.height
            )
            for det in tileDets {
                let mapped = det.rect.offsetBy(dx: tileRect.origin.x, dy: tileRect.origin.y)
                let candArea = max(0.0, mapped.width * mapped.height)
                let overlapsFull = fullCandidates.contains { full in
                    let inter = mapped.intersection(full.rect)
                    let interArea = inter.isNull ? 0.0 : inter.width * inter.height
                    let fullArea = max(0.0, full.rect.width * full.rect.height)
                    let minArea = min(candArea, fullArea)
                    return minArea > 0 && Float(interArea / minArea) >= 0.40
                }
                if !overlapsFull {
                    extraCandidates.append((rect: mapped, score: det.score))
                }
            }
        }

        guard !extraCandidates.isEmpty else { return [] }
        let sorted = extraCandidates.sorted { $0.score > $1.score }
        var kept: [(rect: CGRect, score: Float)] = []
        for cand in sorted {
            let ca = max(0.0, cand.rect.width * cand.rect.height)
            let suppressed = kept.contains { existing in
                let ea = max(0.0, existing.rect.width * existing.rect.height)
                let inter = cand.rect.intersection(existing.rect)
                let interArea = inter.isNull ? 0.0 : inter.width * inter.height
                let unionArea = ca + ea - interArea
                let iou = unionArea > 0 ? Float(interArea / unionArea) : 0.0
                let minArea = min(ca, ea)
                let ioMin = minArea > 0 ? Float(interArea / minArea) : 0.0
                return iou >= nmsIoUThreshold || ioMin >= 0.65
            }
            if !suppressed {
                kept.append(cand)
            }
        }
        return kept
    }
}
