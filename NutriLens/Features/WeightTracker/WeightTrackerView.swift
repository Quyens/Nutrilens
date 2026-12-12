//
//  WeightTrackerView.swift
//  NutriLens
//
//  Fresh Botanical V2.0: Weight Tracker, BMI/BMR/TDEE Dashboard & Daily Streak (🔥)
//  Syncs to FastAPI backend (/api/v1/weights -> Supabase weight_logs) & Apple HealthKit.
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

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.22, green: 0.72, blue: 0.44),
            Color(red: 0.10, green: 0.58, blue: 0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init() {}

    private var latestEntry: WeightLogEntry? { logs.last }

    public var body: some View {
        VStack(spacing: 0) {
            // Custom Fresh Botanical Header
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(brandGradient)
                        .frame(width: 36, height: 36)
                    Image(systemName: "scalemass.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Cân nặng & BMI")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text("Theo dõi tiến độ cơ thể & năng lượng TDEE")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.textSecondary)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(red: 0.12, green: 0.42, blue: 0.28))
                        .frame(width: 34, height: 34)
                        .background(Color.white)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.06), radius: 5, x: 0, y: 2)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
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
                            tint: Color(red: 0.10, green: 0.58, blue: 0.34),
                            title: "Chỉ số BMI",
                            value: bmiText,
                            subtitle: bmiCat
                        )
                    }

                    if let latest = latestEntry {
                        let bmr = WeightAndStreakService.computeBMR(weightKg: latest.weightKg, heightCm: latest.heightCm)
                        let tdee = WeightAndStreakService.computeTDEE(bmr: bmr)
                        HStack(spacing: 12) {
                            summaryCard(icon: "bolt.heart.fill", tint: .pink, title: "BMR cơ bản", value: "\(bmr) kcal", subtitle: "Mifflin-St Jeor")
                            summaryCard(icon: "flame.circle.fill", tint: .blue, title: "TDEE mục tiêu", value: "\(tdee) kcal", subtitle: "Vận động trung bình")
                        }
                    }

                    // Weight Curve Chart
                    if logs.count >= 2 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Biểu đồ tiến độ cân nặng (kg)")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)

                            Chart(logs) { item in
                                AreaMark(
                                    x: .value("Ngày", item.recordedAt),
                                    y: .value("Cân nặng", item.weightKg)
                                )
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(red: 0.22, green: 0.72, blue: 0.44).opacity(0.25), .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .interpolationMethod(.catmullRom)

                                LineMark(
                                    x: .value("Ngày", item.recordedAt),
                                    y: .value("Cân nặng", item.weightKg)
                                )
                                .foregroundStyle(Color(red: 0.10, green: 0.58, blue: 0.34))
                                .lineStyle(StrokeStyle(lineWidth: 2.5))
                                .interpolationMethod(.catmullRom)

                                PointMark(
                                    x: .value("Ngày", item.recordedAt),
                                    y: .value("Cân nặng", item.weightKg)
                                )
                                .foregroundStyle(Color(red: 0.10, green: 0.58, blue: 0.34))
                            }
                            .frame(height: 180)
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
                    }

                    // Quick Add Weight Form
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ghi nhận cân nặng mới")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        HStack(spacing: 10) {
                            TextField("Cân nặng (kg)", text: $weightInput)
                                .keyboardType(.decimalPad)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                            TextField("Chiều cao (cm)", text: $heightInput)
                                .keyboardType(.decimalPad)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))
                        }

                        TextField("Ghi chú (tùy chọn)", text: $noteInput)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                        Button {
                            addWeight()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                Text("Lưu cân nặng")
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)

                    // Recent Logs List
                    if !logs.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Lịch sử cân nặng")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)

                            ForEach(logs.reversed()) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(String(format: "%.1f kg · BMI %.1f (%@)", item.weightKg, item.bmi, item.bmiCategory))
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(AppColors.textPrimary)
                                        Text(item.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.system(size: 11.5))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        logs = WeightAndStreakService.deleteWeightLog(id: item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 13))
                                            .foregroundColor(.red.opacity(0.8))
                                            .padding(8)
                                            .background(Color.red.opacity(0.08))
                                            .clipShape(Circle())
                                    }
                                }
                                .padding(12)
                                .background(Color.white.opacity(0.95))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                Color(red: 0.96, green: 0.985, blue: 0.97)
                Image("botanical_wallpaper")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.55)
            }
            .ignoresSafeArea()
        }
    }

    private func summaryCard(icon: String, tint: Color, title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(tint)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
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
        .padding(14)
        .background(Color.white.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }

    private func addWeight() {
        guard let w = Double(weightInput.replacingOccurrences(of: ",", with: ".")), w > 20, w < 300 else { return }
        let h = Double(heightInput.replacingOccurrences(of: ",", with: ".")) ?? 168.0
        let entry = WeightLogEntry(weightKg: w, heightCm: h, note: noteInput.isEmpty ? nil : noteInput)
        logs = WeightAndStreakService.saveWeightLog(entry)
        let savedNote = noteInput.isEmpty ? nil : noteInput
        weightInput = ""
        noteInput = ""
        Task {
            await HealthKitService.shared.saveBodyWeight(kilograms: w)
            await NutriLensAPIClient.shared.syncWeightLog(weightKg: w, heightCm: h, note: savedNote)
        }
    }
}
