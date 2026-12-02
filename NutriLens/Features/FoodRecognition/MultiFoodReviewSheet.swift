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
    public var isSaving: Bool = false
    public let onAddManualRegion: () -> Void
    public let onStageAllItems: () -> Void
    public let onSaveDirectly: () -> Void
    public let onRetake: () -> Void
    public let onEditDish: ((DetectedFoodRegion) -> Void)?
    public let onDeleteRegion: ((UUID) -> Void)?

    public init(
        regions: Binding<[DetectedFoodRegion]>,
        selectedRegionId: Binding<UUID?>,
        isSaving: Bool = false,
        onAddManualRegion: @escaping () -> Void,
        onStageAllItems: @escaping () -> Void,
        onSaveDirectly: @escaping () -> Void,
        onRetake: @escaping () -> Void,
        onEditDish: ((DetectedFoodRegion) -> Void)? = nil,
        onDeleteRegion: ((UUID) -> Void)? = nil
    ) {
        self._regions = regions
        self._selectedRegionId = selectedRegionId
        self.isSaving = isSaving
        self.onAddManualRegion = onAddManualRegion
        self.onStageAllItems = onStageAllItems
        self.onSaveDirectly = onSaveDirectly
        self.onRetake = onRetake
        self.onEditDish = onEditDish
        self.onDeleteRegion = onDeleteRegion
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
                    macroTotalPill(title: "Béo", value: "\(Int(totalFat))g", color: AppColors.fatCoral)
                }
            }
            .padding(AppSpacing.md)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))

            // Detected Food Cards ScrollView
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: AppSpacing.sm) {
                        ForEach($regions) { $region in
                            multiFoodCard(region: $region)
                                .id(region.id)
                        }
                    }
                }
                .onChange(of: selectedRegionId) { _, newId in
                    if let newId {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo(newId, anchor: .center)
                        }
                    }
                }
            }

            // Bottom action buttons
            VStack(spacing: 8) {
                // Primary: Save directly to Diary
                Button {
                    guard !isSaving else { return }
                    onSaveDirectly()
                } label: {
                    HStack(spacing: 8) {
                        if isSaving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.9)
                            Text("Đang lưu bữa ăn...")
                                .fontWeight(.bold)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Xác nhận & Lưu tất cả vào Nhật ký (\(regions.count) món)")
                                .fontWeight(.bold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: isSaving || regions.isEmpty ?
                                [Color.gray.opacity(0.5), Color.gray.opacity(0.6)] :
                                [AppColors.primaryGreen, AppColors.accentSage],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
                }
                .disabled(isSaving || regions.isEmpty)

                // Secondary: Retake
                Button {
                    onRetake()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.viewfinder")
                        Text("Chụp lại ảnh khác")
                    }
                    .font(AppTypography.subheadline)
                    .foregroundColor(Color.white.opacity(0.75))
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(AppSpacing.md)
        .padding(.bottom, 90)
        .background(Color(red: 0.08, green: 0.11, blue: 0.09).ignoresSafeArea())
    }

    // MARK: - Subviews

    private func macroTotalPill(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color.white.opacity(0.6))
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func multiFoodCard(region: Binding<DetectedFoodRegion>) -> some View {
        let isSelected = region.wrappedValue.id == selectedRegionId

        return VStack(spacing: 8) {
            HStack(spacing: AppSpacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(region.wrappedValue.primaryCandidate.vietnameseName)
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)

                        // Status Badge
                        Text(region.wrappedValue.verificationStatus.rawValue)
                            .font(.system(size: 9, weight: .medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppColors.accentSage.opacity(0.2))
                            .foregroundColor(AppColors.forestGreen)
                            .clipShape(Capsule())

                        if region.wrappedValue.isLowConfidenceWarning {
                            Text("Cần kiểm tra")
                                .font(.system(size: 9, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppColors.calorieGold.opacity(0.2))
                                .foregroundColor(AppColors.calorieGold)
                                .clipShape(Capsule())
                        }
                    }

                    Text(region.wrappedValue.primaryCandidate.name)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)

                    if region.wrappedValue.isLowConfidenceWarning {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 8))
                                .foregroundColor(AppColors.calorieGold)
                            Text("Độ tin cậy < 70%. Chạm 'Đổi' để sửa hoặc 'Xóa' nếu sai.")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(AppColors.calorieGold)
                        }
                        .padding(.top, 2)
                    }
                }

                Spacer()

                // Edit Dish Button
                if let onEditDish {
                    Button {
                        onEditDish(region.wrappedValue)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "pencil")
                            Text("Đổi")
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(AppColors.primaryAction)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppColors.primaryAction.opacity(0.1))
                        .clipShape(Capsule())
                    }
                }

                // Delete Button
                Button {
                    if let onDeleteRegion {
                        onDeleteRegion(region.wrappedValue.id)
                    } else if let idx = regions.firstIndex(where: { $0.id == region.wrappedValue.id }) {
                        regions.remove(at: idx)
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13))
                        .foregroundColor(AppColors.fatCoral)
                        .padding(6)
                }
            }

            // Portion Slider & Quick Gram Adjustments
            HStack(spacing: 12) {
                Text("\(Int(region.wrappedValue.servingSizeGrams))g")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(AppColors.primaryGreen)
                    .frame(width: 48, alignment: .leading)

                Slider(
                    value: Binding(
                        get: { region.wrappedValue.servingSizeGrams },
                        set: { region.wrappedValue = region.wrappedValue.withServingGrams($0) }
                    ),
                    in: 20...1000,
                    step: 10
                )
                .tint(AppColors.primaryGreen)

                Text("\(Int(region.wrappedValue.scaledNutrition.calories)) kcal")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(AppColors.calorieGold)
                    .frame(width: 64, alignment: .trailing)
            }

            // Alternative candidates pills if available
            if !region.wrappedValue.alternativeCandidates.isEmpty {
                HStack(spacing: 6) {
                    Text("Gợi ý khác:")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(AppColors.textSecondary)

                    ForEach(region.wrappedValue.alternativeCandidates.prefix(2)) { alt in
                        Button {
                            region.wrappedValue = region.wrappedValue.withPrimaryCandidate(alt)
                        } label: {
                            Text(alt.vietnameseName)
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.gray.opacity(0.15))
                                .foregroundColor(AppColors.textPrimary)
                                .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }
            }
        }
        .padding(AppSpacing.sm)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                .stroke(
                    isSelected ? AppColors.accentSage : (region.wrappedValue.isLowConfidenceWarning ? AppColors.calorieGold.opacity(0.8) : Color.clear),
                    lineWidth: isSelected ? 2.5 : (region.wrappedValue.isLowConfidenceWarning ? 1.5 : 0)
                )
        )
        .onTapGesture {
            selectedRegionId = region.wrappedValue.id
        }
    }
}
