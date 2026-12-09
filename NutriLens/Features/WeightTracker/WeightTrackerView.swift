//
//  WeightTrackerView.swift
//  NutriLens
//
//  Trụ cột 3 (V2.0): Weight Tracker, BMI/BMR/TDEE Dashboard & Daily Streak (🔥)
//

import SwiftUI
import Charts

public struct WeightTrackerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var logs: [WeightLogEntry] = WeightAndStreakService.loadWeightLogs()
    @State private var streakDays: Int = WeightAndStreakService.currentStreak()
    @State private var weightInput: String = ""
    @State private var heightInput: String = "168"
    @State private var noteInput: String = ""

    public init() {}

    private var latestEntry: WeightLogEntry? { logs.last }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Streak + BMI Summary Row
                    HStack(spacing: 12) {
                        summaryCard(
                            icon: "flame.fill",
                            tint: .orange,
                            title: "Chuỗi duy trì",
                            value: "\(streakDays) ngày",
                            subtitle: "Ghi nhận liên tiếp"
                        )

                        let bmiText = latestEntry.map { String(format: "%.1f", $0.bmi) } ?? "--"
                        let bmiCat = latestEntry?.bmiCategory ?? "Chưa có dữ liệu"
                        summaryCard(
                            icon: "figure.stand",
                            tint: AppColors.primary,
                            title: "Chỉ số BMI",
                            value: bmiText,
                            subtitle: bmiCat
                        )
                    }

                    if let latest = latestEntry {
                        let bmr = WeightAndStreakService.computeBMR(weightKg: latest.weightKg, heightCm: latest.heightCm)
                        let tdee = WeightAndStreakService.computeTDEE(bmr: bmr)
                        HStack(spacing: 12) {
                            summaryCard(icon: "bolt.heart.fill", tint: .pink, title: "BMR ước tính", value: "\(bmr) kcal", subtitle: "Trao đổi chất cơ bản")
                            summaryCard(icon: "flame.circle.fill", tint: .blue, title: "TDEE mục tiêu", value: "\(tdee) kcal", subtitle: "Vận động trung bình")
                        }
                    }

                    // Weight Curve Chart
                    if logs.count >= 2 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Biểu đồ tiến độ cân nặng (kg)")
                                .font(AppTypography.headline)
                                .foregroundColor(AppColors.textPrimary)

                            Chart(logs) { item in
                                LineMark(
                                    x: .value("Ngày", item.recordedAt),
                                    y: .value("Cân nặng", item.weightKg)
                                )
                                .foregroundStyle(AppColors.primary)
                                .interpolationMethod(.catmullRom)

                                PointMark(
                                    x: .value("Ngày", item.recordedAt),
                                    y: .value("Cân nặng", item.weightKg)
                                )
                                .foregroundStyle(AppColors.primary)
                            }
                            .frame(height: 180)
                        }
                        .padding(14)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Quick Add Weight Form
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ghi nhận cân nặng mới")
                            .font(AppTypography.headline)
                            .foregroundColor(AppColors.textPrimary)

                        HStack(spacing: 10) {
                            TextField("Cân nặng (kg)", text: $weightInput)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                            TextField("Chiều cao (cm)", text: $heightInput)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                        }

                        TextField("Ghi chú (tùy chọn)", text: $noteInput)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            addWeight()
                        } label: {
                            Text("Lưu cân nặng")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(AppColors.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(14)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Recent Logs List
                    if !logs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Lịch sử cân nặng")
                                .font(AppTypography.headline)
                                .foregroundColor(AppColors.textPrimary)

                            ForEach(logs.reversed()) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(String(format: "%.1f kg · BMI %.1f (%@)", item.weightKg, item.bmi, item.bmiCategory))
                                            .font(.system(size: 14, weight: .semibold))
                                        Text(item.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.system(size: 11))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        logs = WeightAndStreakService.deleteWeightLog(id: item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 13))
                                    }
                                }
                                .padding(10)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(AppColors.background.ignoresSafeArea())
            .navigationTitle("Cân nặng & Chuỗi ngày")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(AppColors.primary)
                }
            }
        }
    }

    private func summaryCard(icon: String, tint: Color, title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(tint)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColors.textSecondary)
            }
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(AppColors.textPrimary)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func addWeight() {
        guard let w = Double(weightInput.replacingOccurrences(of: ",", with: ".")), w > 20, w < 300 else { return }
        let h = Double(heightInput.replacingOccurrences(of: ",", with: ".")) ?? 168.0
        let entry = WeightLogEntry(weightKg: w, heightCm: h, note: noteInput.isEmpty ? nil : noteInput)
        logs = WeightAndStreakService.saveWeightLog(entry)
        weightInput = ""
        noteInput = ""
        Task {
            await HealthKitService.shared.saveBodyWeight(kilograms: w)
        }
    }
}
