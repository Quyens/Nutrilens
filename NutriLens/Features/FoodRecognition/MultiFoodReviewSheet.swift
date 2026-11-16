//
//  MultiFoodReviewSheet.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App — Phase 07.
//  Multi-food review and adjustment sheet allowing independent portion tuning,
//  candidate swap, and bulk staging into the meal tracking tray.
//

import SwiftUI

public struct MultiFoodReviewSheet: View {
    @Binding public var regions: [DetectedFoodRegion]
    @Binding public var selectedRegionId: UUID?
    public let onAddManualRegion: () -> Void
    public let onStageAllItems: () -> Void
    public let onSaveDirectly: () -> Void
    public let onRetake: () -> Void

    @State private var regionForCandidateSwap: DetectedFoodRegion? = nil

    public init(
        regions: Binding<[DetectedFoodRegion]>,
        selectedRegionId: Binding<UUID?>,
        onAddManualRegion: @escaping () -> Void,
        onStageAllItems: @escaping () -> Void,
        onSaveDirectly: @escaping () -> Void,
        onRetake: @escaping () -> Void
    ) {
        self._regions = regions
        self._selectedRegionId = selectedRegionId
        self.onAddManualRegion = onAddManualRegion
        self.onStageAllItems = onStageAllItems
        self.onSaveDirectly = onSaveDirectly
        self.onRetake = onRetake
    }

    // Aggregates
    private var totalCalories: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.calories }
    }
    private var totalProtein: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.proteinGrams }
    }
    private var totalCarbs: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.carbGrams }
    }
    private var totalFat: Double {
        regions.reduce(0.0) { $0 + $1.scaledNutrition.fatGrams }
    }

    public var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Header summary card
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bữa ăn nhiều món (\(regions.count) món)")
                            .font(AppTypography.headline)
                            .foregroundColor(.white)

                        Text("Chạm vào từng món để điều chỉnh khẩu phần")
                            .font(AppTypography.caption)
                            .foregroundColor(Color.white.opacity(0.7))
                    }

                    Spacer()

                    // Add manual region button
                    Button {
                        onAddManualRegion()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                            Text("Thêm món")
                        }
                        .font(AppTypography.captionBold)
                        .foregroundColor(AppColors.accentSage)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AppColors.primaryGreen.opacity(0.3))
                        .clipShape(Capsule())
                    }
                }

                // Macro Totals Pills
                HStack(spacing: 8) {
                    macroTotalPill(title: "Calo", value: "\(Int(totalCalories)) kcal", color: AppColors.calorieGold)
                    macroTotalPill(title: "Đạm", value: "\(Int(totalProtein))g", color: AppColors.proteinBlue)
                    macroTotalPill(title: "Carb", value: "\(Int(totalCarbs))g", color: AppColors.carbAmber)
                    macroTotalPill(title: "Béo", value: "\(Int(totalFat))g", color: AppColors.fatPink)
                }
            }
            .padding(AppSpacing.md)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))

            // Detected Food Cards ScrollView
            ScrollView {
                VStack(spacing: AppSpacing.sm) {
                    ForEach($regions) { $region in
                        multiFoodCard(region: $region)
                    }
                }
            }

            // Bottom action buttons
            VStack(spacing: 8) {
                // Primary: Stage all to Meal Tray
                Button {
                    onStageAllItems()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "tray.and.arrow.down.fill")
                        Text("Thêm tất cả vào khay bữa ăn (\(regions.count) món)")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [AppColors.primaryGreen, AppColors.accentSage],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
                }

                // Secondary: Save directly to Diary
                Button {
                    onSaveDirectly()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle")
                        Text("Lưu trực tiếp vào Nhật ký")
                    }
                    .font(AppTypography.subheadlineBold)
                    .foregroundColor(AppColors.accentSage)
                    .padding(.vertical, 8)
                }
            }
        }
        .padding(AppSpacing.md)
        .background(Color(red: 0.08, green: 0.11, blue: 0.09).ignoresSafeArea())
    }

    // MARK: - Subviews

    private func macroTotalPill(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color.white.opacity(0.6))
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private func multiFoodCard(region: Binding<DetectedFoodRegion>) -> some View {
        let isSelected = region.id == selectedRegionId
        let dish = region.wrappedValue.primaryCandidate
        let scaled = region.wrappedValue.scaledNutrition

        VStack(spacing: 10) {
            // Top Row: Title, Confidence Pill, Remove
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(dish.vietnameseName)
                            .font(AppTypography.headline)
                            .foregroundColor(.white)

                        Text("\(Int(region.wrappedValue.confidence * 100))%")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(AppColors.accentSage)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppColors.primaryGreen.opacity(0.3))
                            .clipShape(Capsule())
                    }

                    Text(dish.name)
                        .font(AppTypography.caption)
                        .foregroundColor(Color.white.opacity(0.6))
                }

                Spacer()

                // Delete button
                Button {
                    regions.removeAll { $0.id == region.id }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(Color.white.opacity(0.6))
                        .padding(8)
                }
                .accessibilityLabel("Xóa món \(dish.vietnameseName)")
            }

            // Portion Slider & Grams
            VStack(spacing: 4) {
                HStack {
                    Text("Khẩu phần:")
                        .font(AppTypography.caption)
                        .foregroundColor(Color.white.opacity(0.7))

                    Spacer()

                    Text("\(Int(region.wrappedValue.servingSizeGrams))g")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.accentSage)
                }

                Slider(
                    value: Binding(
                        get: { region.wrappedValue.servingSizeGrams },
                        set: { newGrams in
                            region.wrappedValue = region.wrappedValue.withServingGrams(newGrams)
                        }
                    ),
                    in: 50...800,
                    step: 10
                )
                .tint(AppColors.accentSage)
            }

            // Scaled Macro Row
            HStack(spacing: 12) {
                Label("\(Int(scaled.calories)) kcal", systemImage: "flame.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColors.calorieGold)

                Label("Đ: \(Int(scaled.proteinGrams))g", systemImage: "bolt.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColors.proteinBlue)

                Label("C: \(Int(scaled.carbGrams))g", systemImage: "leaf.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColors.carbAmber)

                Label("B: \(Int(scaled.fatGrams))g", systemImage: "drop.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColors.fatPink)

                Spacer()
            }

            // Alternative Candidates (Swap Dish if misclassified)
            if !region.wrappedValue.alternativeCandidates.isEmpty {
                HStack(spacing: 6) {
                    Text("Đổi món:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.6))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(region.wrappedValue.alternativeCandidates) { alt in
                                Button {
                                    region.wrappedValue = region.wrappedValue.withPrimaryCandidate(alt)
                                } label: {
                                    Text(alt.vietnameseName)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(AppColors.accentSage)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.white.opacity(0.1))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(AppSpacing.sm)
        .background(
            isSelected
                ? AppColors.primaryGreen.opacity(0.2)
                : Color.white.opacity(0.05)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                .stroke(
                    isSelected ? AppColors.accentSage : Color.white.opacity(0.12),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .onTapGesture {
            selectedRegionId = region.id
        }
    }
}

