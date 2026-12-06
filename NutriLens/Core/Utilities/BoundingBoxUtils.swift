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

    /// Calculates the aspect-fit content frame of an image inside a container view.
    public static func aspectFitRect(imageSize: CGSize, in containerSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, containerSize.width > 0, containerSize.height > 0 else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let imageAspect = imageSize.width / imageSize.height
        let containerAspect = containerSize.width / containerSize.height

        if imageAspect > containerAspect {
            // Limited by width (letterboxed vertically)
            let width = containerSize.width
            let height = width / imageAspect
            let y = (containerSize.height - height) / 2.0
            return CGRect(x: 0, y: y, width: width, height: height)
        } else {
            // Limited by height (pillarboxed horizontally)
            let height = containerSize.height
            let width = height * imageAspect
            let x = (containerSize.width - width) / 2.0
            return CGRect(x: x, y: 0, width: width, height: height)
        }
    }

    /// Converts normalized coordinates [0..1] to pixel/point rect inside a specific content rect (e.g. aspect-fitted image frame).
    public static func normalizedToViewRect(box: BoundingBox, in contentRect: CGRect) -> CGRect {
        guard contentRect.width > 0, contentRect.height > 0 else { return .zero }
        let clamped = clampNormalizedBox(box)
        return CGRect(
            x: contentRect.origin.x + (clamped.x * contentRect.width),
            y: contentRect.origin.y + (clamped.y * contentRect.height),
            width: clamped.width * contentRect.width,
            height: clamped.height * contentRect.height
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

    /// Normalizes a view rect located within a content rect back to unit image space [0..1].
    public static func viewRectToNormalized(rect: CGRect, in contentRect: CGRect) -> BoundingBox {
        guard contentRect.width > 0, contentRect.height > 0 else {
            return BoundingBox(x: 0, y: 0, width: 1, height: 1)
        }
        let norm = BoundingBox(
            x: (rect.origin.x - contentRect.origin.x) / contentRect.width,
            y: (rect.origin.y - contentRect.origin.y) / contentRect.height,
            width: rect.width / contentRect.width,
            height: rect.height / contentRect.height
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

    /// Calculates Intersection-over-Minimum-Area (IoMin) between two bounding boxes.
    /// This measures containment/enclosure: if a smaller box is substantially enclosed by a larger container box
    /// or duplicate proposal, IoMin approaches 1.0 even if the union is large and IoU is small.
    public static func intersectionOverMinArea(box1: BoundingBox, box2: BoundingBox) -> Double {
        let r1 = CGRect(x: box1.x, y: box1.y, width: box1.width, height: box1.height)
        let r2 = CGRect(x: box2.x, y: box2.y, width: box2.width, height: box2.height)

        let intersection = r1.intersection(r2)
        if intersection.isNull || intersection.isEmpty {
            return 0.0
        }

        let intersectionArea = Double(intersection.width * intersection.height)
        let a1 = Double(r1.width * r1.height)
        let a2 = Double(r2.width * r2.height)
        let minArea = min(a1, a2)

        guard minArea > 0 else { return 0.0 }
        return max(0.0, min(1.0, intersectionArea / minArea))
    }

    /// Performs Non-Maximum Suppression (NMS) with dual-criteria filtering:
    /// 1. Standard IoU threshold (default 0.45) for partial spatial overlap.
    /// 2. IoMin containment threshold (default 0.75) to eliminate duplicate enclosing/container boxes without removing legitimate nearby dishes.
    public static func nonMaximumSuppression(
        regions: [DetectedFoodRegion],
        iouThreshold: Double = 0.45,
        ioMinThreshold: Double = 0.75
    ) -> [DetectedFoodRegion] {
        guard regions.count > 1 else { return regions }

        let sorted = regions.sorted { $0.confidence > $1.confidence }
        var kept: [DetectedFoodRegion] = []

        for candidate in sorted {
            var shouldKeep = true
            for accepted in kept {
                let iou = intersectionOverUnion(box1: candidate.boundingBox, box2: accepted.boundingBox)
                let ioMin = intersectionOverMinArea(box1: candidate.boundingBox, box2: accepted.boundingBox)
                if iou >= iouThreshold || ioMin >= ioMinThreshold {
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
    /// Safely crops a normalized sub-region (in normalized SwiftUI coordinates: top-left origin) from a UIImage.
    public static func cropImage(from uiImage: UIImage, normalizedBox: BoundingBox, paddingRatio: CGFloat = 0.08) -> UIImage? {
        guard let cgImage = uiImage.cgImage else { return nil }
        guard let croppedCG = cropCGImage(from: cgImage, normalizedBox: normalizedBox, paddingRatio: paddingRatio) else {
            return nil
        }
        return UIImage(cgImage: croppedCG, scale: uiImage.scale, orientation: uiImage.imageOrientation)
    }
    #endif

    /// Safely crops a normalized sub-region (in normalized SwiftUI coordinates: top-left origin) from a CGImage.
    public static func cropCGImage(from cgImage: CGImage, normalizedBox: BoundingBox, paddingRatio: CGFloat = 0.08) -> CGImage? {
        let imgW = CGFloat(cgImage.width)
        let imgH = CGFloat(cgImage.height)
        guard imgW > 0, imgH > 0 else { return nil }

        let clamped = clampNormalizedBox(normalizedBox)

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
        return cgImage.cropping(to: cropRect)
    }
}
