//
//  MultiFoodBoundingBoxOverlayView.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Interactive bounding box overlay displaying localized food regions, confidence badges,
//  selection highlights, deletion handles, and manual region creation.
//

import SwiftUI

public struct MultiFoodBoundingBoxOverlayView: View {
    public let regions: [DetectedFoodRegion]
    public let selectedRegionId: UUID?
    public let imageSize: CGSize?
    public let onSelectRegion: (UUID) -> Void
    public let onDeleteRegion: (UUID) -> Void
    public let onAddRegion: ((BoundingBox) -> Void)?

    @State private var dragStartPoint: CGPoint? = nil
    @State private var currentDragPoint: CGPoint? = nil
    @State private var isDrawingNewBox: Bool = false

    public init(
        regions: [DetectedFoodRegion],
        selectedRegionId: UUID?,
        imageSize: CGSize? = nil,
        onSelectRegion: @escaping (UUID) -> Void,
        onDeleteRegion: @escaping (UUID) -> Void,
        onAddRegion: ((BoundingBox) -> Void)? = nil
    ) {
        self.regions = regions
        self.selectedRegionId = selectedRegionId
        self.imageSize = imageSize
        self.onSelectRegion = onSelectRegion
        self.onDeleteRegion = onDeleteRegion
        self.onAddRegion = onAddRegion
    }

    public var body: some View {
        GeometryReader { geometry in
            let viewSize = geometry.size
            let contentRect: CGRect = {
                if let imageSize = imageSize, imageSize.width > 0, imageSize.height > 0 {
                    return BoundingBoxUtils.aspectFitRect(imageSize: imageSize, in: viewSize)
                }
                return CGRect(origin: .zero, size: viewSize)
            }()

            ZStack(alignment: .topLeading) {
                // Background gesture canvas for drawing new regions
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 15)
                            .onChanged { value in
                                guard onAddRegion != nil else { return }
                                if dragStartPoint == nil {
                                    dragStartPoint = value.startLocation
                                    isDrawingNewBox = true
                                }
                                currentDragPoint = value.location
                            }
                            .onEnded { value in
                                guard onAddRegion != nil,
                                      let start = dragStartPoint else {
                                    dragStartPoint = nil
                                    currentDragPoint = nil
                                    isDrawingNewBox = false
                                    return
                                }

                                let end = value.location
                                let minX = min(start.x, end.x)
                                let minY = min(start.y, end.y)
                                let width = abs(end.x - start.x)
                                let height = abs(end.y - start.y)

                                if width > 25 && height > 25 && contentRect.width > 0 && contentRect.height > 0 {
                                    let drawnRect = CGRect(x: minX, y: minY, width: width, height: height)
                                    let normBox = BoundingBoxUtils.viewRectToNormalized(rect: drawnRect, in: contentRect)
                                    onAddRegion?(normBox)
                                }

                                dragStartPoint = nil
                                currentDragPoint = nil
                                isDrawingNewBox = false
                            }
                    )

                // Currently drawn rectangle while dragging
                if isDrawingNewBox, let start = dragStartPoint, let current = currentDragPoint {
                    let rect = CGRect(
                        x: min(start.x, current.x),
                        y: min(start.y, current.y),
                        width: abs(current.x - start.x),
                        height: abs(current.y - start.y)
                    )

                    Rectangle()
                        .stroke(AppColors.calorieGold, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .background(AppColors.calorieGold.opacity(0.15))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }

                // Render each detected food region
                ForEach(regions) { region in
                    let isSelected = region.id == selectedRegionId
                    let rect = BoundingBoxUtils.normalizedToViewRect(box: region.boundingBox, in: contentRect)
                    let strokeColor: Color = {
                        if isSelected {
                            return AppColors.accentSage
                        } else if region.isLowConfidenceWarning {
                            return AppColors.calorieGold
                        } else {
                            return Color.white.opacity(0.85)
                        }
                    }()

                    ZStack(alignment: .topLeading) {
                        // Bounding Box Rectangle
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(
                                strokeColor,
                                lineWidth: isSelected ? 3.0 : (region.isLowConfidenceWarning ? 2.0 : 1.5)
                            )
                            .background(
                                isSelected ? AppColors.accentSage.opacity(0.18) :
                                (region.isLowConfidenceWarning ? AppColors.calorieGold.opacity(0.10) : Color.black.opacity(0.08))
                            )
                            .shadow(
                                color: isSelected ? AppColors.accentSage.opacity(0.6) :
                                (region.isLowConfidenceWarning ? AppColors.calorieGold.opacity(0.4) : Color.black.opacity(0.4)),
                                radius: isSelected ? 8 : 2
                            )

                        // Top Dish Header Pill
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 4) {
                                Image(systemName: "fork.knife")
                                    .font(.system(size: 9, weight: .bold))

                                Text(region.primaryCandidate.vietnameseName)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .lineLimit(1)

                                Text("\(Int(region.classificationConfidence * 100))%")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(confidenceColor(region.classificationConfidence))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Color.black.opacity(0.4))
                                    .clipShape(Capsule())

                                if region.isLowConfidenceWarning {
                                    HStack(spacing: 2) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.system(size: 7))
                                        Text("Cần kiểm tra")
                                            .font(.system(size: 8, weight: .bold))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(AppColors.calorieGold)
                                    .clipShape(Capsule())
                                }

                                Spacer(minLength: 0)

                                // Delete handle
                                Button {
                                    onDeleteRegion(region.id)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color.white.opacity(0.9))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Xóa vùng món \(region.primaryCandidate.vietnameseName)")
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                isSelected ? AppColors.forestGreen :
                                (region.isLowConfidenceWarning ? Color(red: 0.35, green: 0.25, blue: 0.05).opacity(0.9) : Color.black.opacity(0.75))
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .offset(y: -22)

                            Spacer()
                        }
                    }
                    .frame(width: max(20, rect.width), height: max(20, rect.height))
                    .position(x: rect.midX, y: rect.midY)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelectRegion(region.id)
                    }
                }
            }
        }
    }

    private func confidenceColor(_ conf: Double) -> Color {
        if conf >= 0.85 {
            return AppColors.accentSage
        } else if conf >= 0.70 {
            return AppColors.calorieGold
        } else {
            return AppColors.carbAmber
        }
    }
}
