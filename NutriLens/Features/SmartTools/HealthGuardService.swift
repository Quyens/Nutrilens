//
//  HealthGuardService.swift
//  NutriLens
//
//  V3.0 Clinical Decision Support: Personalized Health Guard, Allergen Alerts & Meal Score (0-100).
//

import Foundation
import SwiftUI

public enum HealthCondition: String, CaseIterable, Codable, Identifiable, Sendable {
    case diabetesLowSugar = "diabetes_low_sugar"
    case hypertensionLowSodium = "hypertension_low_sodium"
    case goutLowPurine = "gout_low_purine"
    case fatLoss = "fat_loss"
    case muscleGain = "muscle_gain"
    case vegetarian = "vegetarian"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .diabetesLowSugar: return "Tiểu đường / Ít đường"
        case .hypertensionLowSodium: return "Cao huyết áp / Ít muối"
        case .goutLowPurine: return "Gout / Hạn chế Purine"
        case .fatLoss: return "Giảm mỡ / Ít chất béo"
        case .muscleGain: return "Tăng cơ / Giàu đạm"
        case .vegetarian: return "Ăn chay"
        }
    }

    public var subtitle: String {
        switch self {
        case .diabetesLowSugar: return "Cảnh báo món nhiều tinh bột nhanh & đường"
        case .hypertensionLowSodium: return "Cảnh báo món nước mắm, nước lèo nhiều Natri"
        case .goutLowPurine: return "Cảnh báo nội tạng, hải sản, thịt đỏ đậm đặc"
        case .fatLoss: return "Ưu tiên món < 450 kcal, chất béo thấp"
        case .muscleGain: return "Ưu tiên món giàu protein >= 25g/phần"
        case .vegetarian: return "Cảnh báo món chứa thịt, cá, hải sản"
        }
    }

    public var icon: String {
        switch self {
        case .diabetesLowSugar: return "drop.degreesign.fill"
        case .hypertensionLowSodium: return "heart.text.square.fill"
        case .goutLowPurine: return "cross.case.fill"
        case .fatLoss: return "flame.fill"
        case .muscleGain: return "dumbbell.fill"
        case .vegetarian: return "leaf.fill"
        }
    }
}

public enum FoodAllergen: String, CaseIterable, Codable, Identifiable, Sendable {
    case seafood = "seafood"
    case peanuts = "peanuts"
    case dairy = "dairy"
    case gluten = "gluten"
    case egg = "egg"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .seafood: return "Hải sản / Tôm cua cá"
        case .peanuts: return "Đậu phộng / Hạt"
        case .dairy: return "Sữa / Lactose"
        case .gluten: return "Gluten / Bánh mì"
        case .egg: return "Trứng"
        }
    }

    public var keywords: [String] {
        switch self {
        case .seafood: return ["tôm", "cua", "cá", "mực", "hải sản", "mắm tôm", "chả cá", "nghêu", "sò", "shrimp", "fish", "crab", "seafood"]
        case .peanuts: return ["đậu phộng", "lạc", "mè", "peanut", "nut"]
        case .dairy: return ["sữa", "phô mai", "bơ", "kem", "trà sữa", "cà phê sữa", "milk", "cheese", "dairy", "yogurt"]
        case .gluten: return ["bánh mì", "mì", "mì gói", "bột mì", "pasta", "bread", "wheat", "noodle"]
        case .egg: return ["trứng", "ốp la", "chả trứng", "egg"]
        }
    }
}

public struct HealthGuardProfile: Codable, Equatable, Sendable {
    public var conditions: Set<HealthCondition>
    public var allergens: Set<FoodAllergen>

    public init(conditions: Set<HealthCondition> = [], allergens: Set<FoodAllergen> = []) {
        self.conditions = conditions
        self.allergens = allergens
    }

    public var activeCount: Int {
        conditions.count + allergens.count
    }
}

@MainActor
public final class HealthGuardStore: ObservableObject {
    public static let shared = HealthGuardStore()
    private static let storageKey = "nutrilens.v3.health_guard_profile"

    @Published public var profile: HealthGuardProfile {
        didSet { save() }
    }

    public init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(HealthGuardProfile.self, from: data) {
            self.profile = decoded
        } else {
            self.profile = HealthGuardProfile()
        }
    }

    public func toggleCondition(_ condition: HealthCondition) {
        if profile.conditions.contains(condition) {
            profile.conditions.remove(condition)
        } else {
            profile.conditions.insert(condition)
        }
    }

    public func toggleAllergen(_ allergen: FoodAllergen) {
        if profile.allergens.contains(allergen) {
            profile.allergens.remove(allergen)
        } else {
            profile.allergens.insert(allergen)
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

public enum HealthGrade: String, Sendable {
    case recommended
    case moderate
    case caution

    public var label: String {
        switch self {
        case .recommended: return "Nên chọn"
        case .moderate: return "Ăn điều độ"
        case .caution: return "Cần hạn chế"
        }
    }

    public var emoji: String {
        switch self {
        case .recommended: return "🟢"
        case .moderate: return "🟡"
        case .caution: return "🔴"
        }
    }

    public var color: Color {
        switch self {
        case .recommended: return Color(red: 0.12, green: 0.62, blue: 0.36)
        case .moderate: return Color(red: 0.85, green: 0.56, blue: 0.08)
        case .caution: return Color(red: 0.86, green: 0.22, blue: 0.24)
        }
    }
}

public struct MealHealthEvaluation: Equatable, Sendable {
    public let score: Int
    public let grade: HealthGrade
    public let allergenAlerts: [String]
    public let warnings: [String]
    public let tips: [String]
}

public enum HealthGuardEngine {
    public static func evaluate(
        dishName: String,
        calories: Double,
        proteinGrams: Double,
        carbGrams: Double,
        fatGrams: Double,
        fiberGrams: Double = 2.0,
        sugarGrams: Double? = nil,
        sodiumMg: Double? = nil,
        remainingCalories: Double? = nil,
        profile: HealthGuardProfile
    ) -> MealHealthEvaluation {
        var score = 88
        var allergenAlerts: [String] = []
        var warnings: [String] = []
        var tips: [String] = []

        let lower = dishName.lowercased()

        // 1. Allergen checks (highest priority)
        for allergen in profile.allergens {
            if allergen.keywords.contains(where: { lower.contains($0) }) {
                allergenAlerts.append("Cảnh báo dị ứng \(allergen.title): phát hiện thành phần liên quan trong \"\(dishName)\".")
                score -= 45
            }
        }

        // 2. Remaining calorie budget fit
        if let rem = remainingCalories {
            if calories > rem + 150 {
                score -= 22
                warnings.append("Món ăn (\(Int(calories)) kcal) vượt ngân sách còn lại hôm nay (\(Int(max(0, rem))) kcal).")
                tips.append("Gợi ý ăn 2/3 khẩu phần hoặc chia sẻ cùng bạn để giữ đúng mục tiêu calo.")
            } else if calories <= rem {
                score += 4
            }
        }

        // 3. Macro balance baseline
        if proteinGrams >= 24 {
            score += 6
        } else if calories >= 450 && proteinGrams < 12 {
            score -= 10
            warnings.append("Tỷ lệ đạm thấp (\(Int(proteinGrams))g) so với năng lượng (\(Int(calories)) kcal).")
        }

        if fiberGrams >= 4 {
            score += 4
        }

        // 4. Health condition rules
        let isSoupOrSalty = lower.contains("phở") || lower.contains("bún") || lower.contains("hủ tiếu") || lower.contains("mì") || lower.contains("mắm") || lower.contains("kho")
        let estimatedSodium = sodiumMg ?? (isSoupOrSalty ? 1350 : 620)

        for condition in profile.conditions {
            switch condition {
            case .diabetesLowSugar:
                let highSugar = (sugarGrams ?? 0) >= 15 || lower.contains("trà sữa") || lower.contains("chè") || lower.contains("cà phê sữa")
                if highSugar || carbGrams >= 65 {
                    score -= 24
                    warnings.append("Tinh bột/đường cao (\(Int(carbGrams))g Carb) — cần lưu ý chỉ số đường huyết.")
                    tips.append("Nên ăn kèm thêm rau xanh trước khi ăn tinh bột và giảm 1/3 lượng cơm/bún.")
                }

            case .hypertensionLowSodium:
                if estimatedSodium >= 1000 {
                    score -= 22
                    warnings.append("Ước tính hàm lượng Natri cao (~\(Int(estimatedSodium)) mg) — không tối ưu cho huyết áp.")
                    tips.append("Bớt lại 1/2 phần nước dùng hoặc nước chấm sẽ giảm ngay ~35–40% lượng muối.")
                }

            case .goutLowPurine:
                let highPurineKeywords = ["lòng", "tôm", "cua", "bò", "hải sản", "mắm tôm", "cháo lòng", "bún bò", "phở bò", "hột vịt lộn"]
                if highPurineKeywords.contains(where: { lower.contains($0) }) {
                    score -= 26
                    warnings.append("Chứa nhóm thực phẩm giàu Purine (nội tạng/thịt đỏ/hải sản) dễ tăng Acid Uric.")
                    tips.append("Uống thêm 300–500ml nước lọc sau bữa ăn và ưu tiên nguồn đạm từ trứng/đậu hũ.")
                }

            case .fatLoss:
                if calories > 520 || fatGrams >= 20 {
                    score -= 18
                    warnings.append("Năng lượng (\(Int(calories)) kcal) hoặc chất béo (\(Int(fatGrams))g) hơi cao cho mục tiêu giảm mỡ.")
                    tips.append("Bỏ da/mỡ hành và thay đồ uống ngọt bằng nước lọc hoặc trà không đường.")
                } else {
                    score += 6
                }

            case .muscleGain:
                if proteinGrams >= 28 {
                    score += 8
                    tips.append("Nguồn đạm rất tốt (\(Int(proteinGrams))g) giúp phục hồi và phát triển cơ bắp.")
                } else if proteinGrams < 15 {
                    score -= 12
                    warnings.append("Chưa đủ đạm cho bữa tăng cơ (mới \(Int(proteinGrams))g).")
                    tips.append("Bổ sung thêm 1 quả trứng luộc hoặc 100g ức gà/thịt nạc.")
                }

            case .vegetarian:
                let meatKeywords = ["bò", "heo", "sườn", "gà", "vịt", "tôm", "cá", "cua", "thịt", "chả lụa", "lòng", "mắm", "pork", "beef", "chicken", "fish", "shrimp"]
                if meatKeywords.contains(where: { lower.contains($0) }) && !lower.contains("chay") {
                    score -= 40
                    warnings.append("Món ăn có chứa thành phần động vật — không phù hợp chế độ Ăn chay.")
                } else {
                    score += 6
                }
            }
        }

        if tips.isEmpty && warnings.isEmpty && allergenAlerts.isEmpty {
            tips.append("Món ăn cân bằng dinh dưỡng và phù hợp với hồ sơ sức khỏe hiện tại của bạn.")
        }

        let clamped = min(100, max(5, score))
        let grade: HealthGrade
        if !allergenAlerts.isEmpty || clamped < 55 {
            grade = .caution
        } else if clamped < 78 {
            grade = .moderate
        } else {
            grade = .recommended
        }

        return MealHealthEvaluation(
            score: clamped,
            grade: grade,
            allergenAlerts: allergenAlerts,
            warnings: warnings,
            tips: tips
        )
    }
}

// MARK: - Fresh Botanical Health Guard Profile Sheet
public struct HealthGuardProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = HealthGuardStore.shared

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.22, green: 0.72, blue: 0.44),
            Color(red: 0.10, green: 0.58, blue: 0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(brandGradient)
                            .frame(width: 38, height: 38)
                        Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Health Guard")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(AppColors.textPrimary)
                        Text("Cảnh báo bệnh lý & dị ứng cá nhân hóa")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.textSecondary)
                    }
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
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Section 1: Health Conditions
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Chế độ sức khỏe & Bệnh lý")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        ForEach(HealthCondition.allCases) { condition in
                            let selected = store.profile.conditions.contains(condition)
                            Button {
                                #if canImport(UIKit)
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                #endif
                                store.toggleCondition(condition)
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? Color(red: 0.14, green: 0.62, blue: 0.36) : Color(red: 0.92, green: 0.97, blue: 0.94))
                                            .frame(width: 38, height: 38)
                                        Image(systemName: condition.icon)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundColor(selected ? .white : Color(red: 0.14, green: 0.56, blue: 0.34))
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(condition.title)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(AppColors.textPrimary)
                                        Text(condition.subtitle)
                                            .font(.system(size: 11.5))
                                            .foregroundColor(AppColors.textSecondary)
                                            .lineLimit(2)
                                    }

                                    Spacer()

                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(selected ? Color(red: 0.12, green: 0.60, blue: 0.35) : Color.gray.opacity(0.35))
                                }
                                .padding(13)
                                .background(Color.white.opacity(0.95))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(selected ? Color(red: 0.18, green: 0.65, blue: 0.40) : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: selected ? 1.5 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Section 2: Allergens
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Dị ứng thực phẩm cần tránh")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(FoodAllergen.allCases) { allergen in
                                let selected = store.profile.allergens.contains(allergen)
                                Button {
                                    #if canImport(UIKit)
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    #endif
                                    store.toggleAllergen(allergen)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: selected ? "exclamationmark.triangle.fill" : "plus.circle")
                                            .font(.system(size: 13, weight: .bold))
                                        Text(allergen.title)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .foregroundColor(selected ? .white : AppColors.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 10)
                                    .background(selected ? Color(red: 0.85, green: 0.24, blue: 0.25) : Color.white.opacity(0.95))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(selected ? Color.clear : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        dismiss()
                    } label: {
                        Text("Lưu hồ sơ Health Guard (\(store.profile.activeCount) bộ lọc)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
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
}
