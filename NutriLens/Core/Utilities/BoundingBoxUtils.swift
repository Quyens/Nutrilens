//
//  BoundingBoxUtils.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  High-precision geometric utilities for coordinate conversion, IoU calculation,
//  Non-Maximum Suppression (NMS), and safe image sub-region cropping.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

public enum BoundingBoxUtils {

    // MARK: - Coordinate System Conversion

    /// Converts normalized Vision coordinates (origin bottom-left, y-up) to normalized SwiftUI/UIKit coordinates (origin top-left, y-down).
    public static func visionToNormalizedSwiftUI(box: BoundingBox) -> BoundingBox {
        let clampedX = max(0.0, min(1.0, box.x))
        let clampedW = max(0.0, min(1.0 - clampedX, box.width))
        let clampedH = max(0.0, min(1.0, box.height))
        let invertedY = max(0.0, min(1.0, 1.0 - box.y - clampedH))
        return BoundingBox(x: clampedX, y: invertedY, width: clampedW, height: clampedH)
    }

    /// Converts normalized SwiftUI/UIKit coordinates (origin top-left, y-down) to normalized Vision coordinates (origin bottom-left, y-up).
    public static func normalizedSwiftUIToVision(box: BoundingBox) -> BoundingBox {
        // Flipping vertically is an involutory transformation
        visionToNormalizedSwiftUI(box: box)
    }

    /// Scales normalized SwiftUI coordinates [0..1] to pixel/point view rect.
    public static func normalizedToViewRect(box: BoundingBox, viewSize: CGSize) -> CGRect {
        guard viewSize.width > 0, viewSize.height > 0 else { return .zero }
        let clamped = clampNormalizedBox(box)
        return CGRect(
            x: clamped.x * viewSize.width,
            y: clamped.y * viewSize.height,
            width: clamped.width * viewSize.width,
            height: clamped.height * viewSize.height
        )
    }

    /// Normalizes a view rect back to unit space [0..1].
    public static func viewRectToNormalized(rect: CGRect, viewSize: CGSize) -> BoundingBox {
        guard viewSize.width > 0, viewSize.height > 0 else {
            return BoundingBox(x: 0, y: 0, width: 1, height: 1)
        }
        let norm = BoundingBox(
            x: rect.origin.x / viewSize.width,
            y: rect.origin.y / viewSize.height,
            width: rect.width / viewSize.width,
            height: rect.height / viewSize.height
        )
        return clampNormalizedBox(norm)
    }

    /// Ensures normalized bounding box stays safely within [0.0 ... 1.0].
    public static func clampNormalizedBox(_ box: BoundingBox) -> BoundingBox {
        let x = max(0.0, min(0.99, box.x))
        let y = max(0.0, min(0.99, box.y))
        let maxW = 1.0 - x
        let maxH = 1.0 - y
        let w = min(maxW, max(0.01, box.width))
        let h = min(maxH, max(0.01, box.height))
        return BoundingBox(x: x, y: y, width: w, height: h)
    }

    // MARK: - Overlap & IoU Calculation

    /// Calculates Intersection-over-Union (IoU) between two bounding boxes.
    public static func intersectionOverUnion(box1: BoundingBox, box2: BoundingBox) -> Double {
        let r1 = CGRect(x: box1.x, y: box1.y, width: box1.width, height: box1.height)
        let r2 = CGRect(x: box2.x, y: box2.y, width: box2.width, height: box2.height)

        let intersection = r1.intersection(r2)
        if intersection.isNull || intersection.isEmpty {
            return 0.0
        }

        let intersectionArea = Double(intersection.width * intersection.height)
        let area1 = Double(r1.width * r1.height)
        let area2 = Double(r2.width * r2.height)
        let unionArea = area1 + area2 - intersectionArea

        guard unionArea > 0 else { return 0.0 }
        return max(0.0, min(1.0, intersectionArea / unionArea))
    }

    /// Performs Non-Maximum Suppression (NMS) to eliminate duplicate/redundant overlapping region detections.
    public static func nonMaximumSuppression(
        regions: [DetectedFoodRegion],
        iouThreshold: Double = 0.50
    ) -> [DetectedFoodRegion] {
        guard regions.count > 1 else { return regions }

        // Sort descending by confidence score
        let sorted = regions.sorted { $0.confidence > $1.confidence }
        var kept: [DetectedFoodRegion] = []

        for candidate in sorted {
            var shouldKeep = true
            for accepted in kept {
                let iou = intersectionOverUnion(box1: candidate.boundingBox, box2: accepted.boundingBox)
                if iou >= iouThreshold {
                    shouldKeep = false
                    break
                }
            }
            if shouldKeep {
                kept.append(candidate)
            }
        }

        return kept
    }

    // MARK: - Safe Image Sub-Region Cropping

    #if canImport(UIKit)
    /// Normalizes image orientation to .up so CoreGraphics pixel coordinates strictly match UIKit / SwiftUI view coordinates.
    public static func normalizeOrientation(image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        UIGraphicsBeginImageContextWithOptions(image.size, false, image.scale)
        image.draw(in: CGRect(origin: .zero, size: image.size))
        let normalized = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return normalized ?? image
    }

    /// Safely crops a normalized sub-region (in normalized SwiftUI coordinates: top-left origin) from a UIImage.
    public static func cropImage(from uiImage: UIImage, normalizedBox: BoundingBox, paddingRatio: CGFloat = 0.04) -> UIImage? {
        let normalizedImage = normalizeOrientation(image: uiImage)
        guard let cgImage = normalizedImage.cgImage else { return nil }

        let imgW = CGFloat(cgImage.width)
        let imgH = CGFloat(cgImage.height)
        guard imgW > 0, imgH > 0 else { return nil }

        let clamped = clampNormalizedBox(normalizedBox)

        // Add contextual margin/padding so food boundaries are not abruptly truncated
        let padX = clamped.width * Double(paddingRatio)
        let padY = clamped.height * Double(paddingRatio)

        let expandedX = max(0.0, clamped.x - padX)
        let expandedY = max(0.0, clamped.y - padY)
        let expandedW = min(1.0 - expandedX, clamped.width + (padX * 2))
        let expandedH = min(1.0 - expandedY, clamped.height + (padY * 2))

        let cropRect = CGRect(
            x: expandedX * imgW,
            y: expandedY * imgH,
            width: expandedW * imgW,
            height: expandedH * imgH
        ).integral

        guard cropRect.width > 5, cropRect.height > 5 else { return nil }

        guard let croppedCg = cgImage.cropping(to: cropRect) else { return nil }
        return UIImage(cgImage: croppedCg, scale: normalizedImage.scale, orientation: .up)
    }
    #endif
}
