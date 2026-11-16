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
    public let onSelectRegion: (UUID) -> Void
    public let onDeleteRegion: (UUID) -> Void
    public let onAddRegion: ((BoundingBox) -> Void)?

    @State private var dragStartPoint: CGPoint? = nil
    @State private var currentDragPoint: CGPoint? = nil
    @State private var isDrawingNewBox: Bool = false

    public init(
        regions: [DetectedFoodRegion],
        selectedRegionId: UUID?,
        onSelectRegion: @escaping (UUID) -> Void,
        onDeleteRegion: @escaping (UUID) -> Void,
        onAddRegion: ((BoundingBox) -> Void)? = nil
    ) {
        self.regions = regions
        self.selectedRegionId = selectedRegionId
        self.onSelectRegion = onSelectRegion
        self.onDeleteRegion = onDeleteRegion
        self.onAddRegion = onAddRegion
    }

    public var body: some View {
        GeometryReader { geometry in
            let viewSize = geometry.size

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

                                if width > 30 && height > 30 && viewSize.width > 0 && viewSize.height > 0 {
                                    let drawnRect = CGRect(x: minX, y: minY, width: width, height: height)
                                    let normBox = BoundingBoxUtils.viewRectToNormalized(rect: drawnRect, viewSize: viewSize)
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
                    let rect = BoundingBoxUtils.normalizedToViewRect(box: region.boundingBox, viewSize: viewSize)

                    ZStack(alignment: .topLeading) {
                        // Bounding Box Rectangle
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(
                                isSelected ? AppColors.accentSage : Color.white.opacity(0.85),
                                lineWidth: isSelected ? 3 : 1.5
                            )
                            .background(
                                (isSelected ? AppColors.accentSage.opacity(0.18) : Color.black.opacity(0.08))
                            )
                            .shadow(
                                color: isSelected ? AppColors.accentSage.opacity(0.6) : Color.black.opacity(0.4),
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

                                Text("\(Int(region.confidence * 100))%")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(confidenceColor(region.confidence))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Color.black.opacity(0.4))
                                    .clipShape(Capsule())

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
                            .padding(.vertical, 4)
                            .background(
                                isSelected
                                    ? AppColors.primaryGreen.opacity(0.95)
                                    : Color.black.opacity(0.75)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .offset(y: -24)
                        }

                        // Corner accent brackets for selected region
                        if isSelected {
                            cornerBrackets(size: 12)
                        }
                    }
                    .frame(width: max(rect.width, 20), height: max(rect.height, 20))
                    .position(x: rect.midX, y: rect.midY)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelectRegion(region.id)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Vùng nhận diện: \(region.primaryCandidate.vietnameseName), độ tin cậy \(Int(region.confidence * 100)) phần trăm")
                }
            }
        }
    }

    // MARK: - Visual Helpers

    private func confidenceColor(_ confidence: Double) -> Color {
        if confidence >= 0.80 {
            return AppColors.accentSage
        } else if confidence >= 0.50 {
            return AppColors.carbAmber
        } else {
            return Color.red.opacity(0.85)
        }
    }

    @ViewBuilder
    private func cornerBrackets(size: CGFloat) -> some View {
        ZStack {
            // Top-left
            VStack {
                HStack {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: size))
                        path.addLine(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: size, y: 0))
                    }
                    .stroke(AppColors.accentSage, lineWidth: 3)
                    .frame(width: size, height: size)
                    Spacer()
                }
                Spacer()
            }

            // Top-right
            VStack {
                HStack {
                    Spacer()
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: size, y: 0))
                        path.addLine(to: CGPoint(x: size, y: size))
                    }
                    .stroke(AppColors.accentSage, lineWidth: 3)
                    .frame(width: size, height: size)
                }
                Spacer()
            }

            // Bottom-left
            VStack {
                Spacer()
                HStack {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: 0, y: size))
                        path.addLine(to: CGPoint(x: size, y: size))
                    }
                    .stroke(AppColors.accentSage, lineWidth: 3)
                    .frame(width: size, height: size)
                    Spacer()
                }
            }

            // Bottom-right
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Path { path in
                        path.move(to: CGPoint(x: size, y: 0))
                        path.addLine(to: CGPoint(x: size, y: size))
                        path.addLine(to: CGPoint(x: 0, y: size))
                    }
                    .stroke(AppColors.accentSage, lineWidth: 3)
                    .frame(width: size, height: size)
                }
            }
        }
    }
}

