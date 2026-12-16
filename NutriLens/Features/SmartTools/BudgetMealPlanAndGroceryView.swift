//
//  BudgetMealPlanAndGroceryView.swift
//  NutriLens
//
//  V3.1: 7-Day Vietnamese Budget Meal Plan Generator (VNĐ) + Smart Categorized Grocery Checklist.
//

import Foundation
import SwiftUI

public enum BudgetDietGoal: String, CaseIterable, Codable, Identifiable, Sendable {
    case fatLoss = "fat_loss"
    case maintenance = "maintenance"
    case muscleGain = "muscle_gain"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fatLoss: return "Giảm cân"
        case .maintenance: return "Giữ dáng"
        case .muscleGain: return "Tăng cơ"
        }
    }

    public var targetCalories: Int {
        switch self {
        case .fatLoss: return 1550
        case .maintenance: return 1950
        case .muscleGain: return 2350
        }
    }
}

public enum GroceryCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case protein = "Thịt · Cá · Trứng"
    case vegetables = "Rau củ · Trái cây"
    case carbs = "Tinh bột · Ngũ cốc"
    case pantry = "Gia vị · Khác"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .protein: return "fish.fill"
        case .vegetables: return "leaf.fill"
        case .carbs: return "takeoutbag.and.cup.and.straw.fill"
        case .pantry: return "drop.fill"
        }
    }
}

public struct BudgetDishOption: Codable, Equatable, Sendable {
    public let name: String
    public let mealSlot: String // "Sáng", "Trưa", "Tối"
    public let estimatedVND: Int
    public let calories: Int
    public let proteinGrams: Int
    public let carbGrams: Int
    public let fatGrams: Int
    public let ingredients: [(name: String, quantity: String, category: GroceryCategory)]

    private enum CodingKeys: String, CodingKey {
        case name, mealSlot, estimatedVND, calories, proteinGrams, carbGrams, fatGrams
    }

    public init(
        name: String,
        mealSlot: String,
        estimatedVND: Int,
        calories: Int,
        proteinGrams: Int,
        carbGrams: Int,
        fatGrams: Int,
        ingredients: [(name: String, quantity: String, category: GroceryCategory)]
    ) {
        self.name = name
        self.mealSlot = mealSlot
        self.estimatedVND = estimatedVND
        self.calories = calories
        self.proteinGrams = proteinGrams
        self.carbGrams = carbGrams
        self.fatGrams = fatGrams
        self.ingredients = ingredients
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        mealSlot = try c.decode(String.self, forKey: .mealSlot)
        estimatedVND = try c.decode(Int.self, forKey: .estimatedVND)
        calories = try c.decode(Int.self, forKey: .calories)
        proteinGrams = try c.decode(Int.self, forKey: .proteinGrams)
        carbGrams = try c.decode(Int.self, forKey: .carbGrams)
        fatGrams = try c.decode(Int.self, forKey: .fatGrams)
        ingredients = []
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(mealSlot, forKey: .mealSlot)
        try c.encode(estimatedVND, forKey: .estimatedVND)
        try c.encode(calories, forKey: .calories)
        try c.encode(proteinGrams, forKey: .proteinGrams)
        try c.encode(carbGrams, forKey: .carbGrams)
        try c.encode(fatGrams, forKey: .fatGrams)
    }

    public static func == (lhs: BudgetDishOption, rhs: BudgetDishOption) -> Bool {
        lhs.name == rhs.name && lhs.mealSlot == rhs.mealSlot && lhs.estimatedVND == rhs.estimatedVND
    }
}

public struct BudgetDayPlan: Identifiable, Equatable, Sendable {
    public let id: Int // 1...7
    public let dayLabel: String
    public let meals: [BudgetDishOption]

    public var totalVND: Int { meals.reduce(0) { $0 + $1.estimatedVND } }
    public var totalCalories: Int { meals.reduce(0) { $0 + $1.calories } }
    public var totalProtein: Int { meals.reduce(0) { $0 + $1.proteinGrams } }
}

public struct GroceryChecklistItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let countSummary: String
    public let category: GroceryCategory
    public var isChecked: Bool
}

public enum BudgetMealPlannerEngine {
    private static let breakfastPool: [BudgetDishOption] = [
        BudgetDishOption(
            name: "Bánh Mì 2 Trứng Ốp La & Dưa Leo",
            mealSlot: "Sáng", estimatedVND: 22000, calories: 410, proteinGrams: 19, carbGrams: 46, fatGrams: 15,
            ingredients: [
                ("Trứng gà", "2 quả", .protein),
                ("Bánh mì ổ", "1 ổ", .carbs),
                ("Dưa leo & cà chua", "100g", .vegetables)
            ]
        ),
        BudgetDishOption(
            name: "Phở Bò Tái Nạm (Tô Vừa)",
            mealSlot: "Sáng", estimatedVND: 42000, calories: 480, proteinGrams: 32, carbGrams: 62, fatGrams: 12,
            ingredients: [
                ("Thịt bò nạc", "100g", .protein),
                ("Bánh phở tươi", "180g", .carbs),
                ("Hành ngò & giá đỗ", "80g", .vegetables),
                ("Gói gia vị phở", "1 phần", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Xôi Đậu Xanh & Trứng Luộc",
            mealSlot: "Sáng", estimatedVND: 20000, calories: 430, proteinGrams: 17, carbGrams: 64, fatGrams: 11,
            ingredients: [
                ("Trứng gà", "2 quả", .protein),
                ("Gạo nếp & đậu xanh", "120g", .carbs),
                ("Hành phi & muối mè", "10g", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Cháo Yến Mạch Thịt Bằm Cà Rốt",
            mealSlot: "Sáng", estimatedVND: 25000, calories: 360, proteinGrams: 24, carbGrams: 45, fatGrams: 8,
            ingredients: [
                ("Thịt heo nạc bằm", "80g", .protein),
                ("Yến mạch cán dẹt", "60g", .carbs),
                ("Cà rốt & hành lá", "80g", .vegetables)
            ]
        ),
        BudgetDishOption(
            name: "Bánh Cuốn Thịt Nạc & Chả Lụa",
            mealSlot: "Sáng", estimatedVND: 30000, calories: 390, proteinGrams: 21, carbGrams: 54, fatGrams: 10,
            ingredients: [
                ("Chả lụa & thịt nạc", "90g", .protein),
                ("Bánh cuốn tươi", "200g", .carbs),
                ("Giá trụng & rau thơm", "80g", .vegetables),
                ("Nước mắm chua ngọt", "20ml", .pantry)
            ]
        )
    ]

    private static let lunchPool: [BudgetDishOption] = [
        BudgetDishOption(
            name: "Cơm Gạo Lứt Ức Gà Áp Chảo & Rau Cải",
            mealSlot: "Trưa", estimatedVND: 35000, calories: 520, proteinGrams: 44, carbGrams: 56, fatGrams: 11,
            ingredients: [
                ("Ức gà phi lê", "160g", .protein),
                ("Gạo lứt / Gạo tẻ", "100g", .carbs),
                ("Rau cải xanh", "150g", .vegetables),
                ("Dầu ô liu & tiêu tỏi", "10ml", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Cơm Tấm Sườn Nạc & Canh Bí Đỏ",
            mealSlot: "Trưa", estimatedVND: 45000, calories: 630, proteinGrams: 35, carbGrams: 74, fatGrams: 19,
            ingredients: [
                ("Sườn cốt lết nạc", "150g", .protein),
                ("Gạo tấm", "120g", .carbs),
                ("Bí đỏ & dưa leo", "150g", .vegetables),
                ("Nước mắm tỏi ớt", "20ml", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Bún Thịt Nướng Nạc & Rau Sống",
            mealSlot: "Trưa", estimatedVND: 40000, calories: 510, proteinGrams: 30, carbGrams: 62, fatGrams: 14,
            ingredients: [
                ("Thịt heo nạc vai", "130g", .protein),
                ("Bún tươi", "200g", .carbs),
                ("Xà lách & dưa leo", "150g", .vegetables),
                ("Đậu phộng rang & nước mắm", "15g", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Cơm Cá Diêu Hồng Kho Tộ & Rau Muống",
            mealSlot: "Trưa", estimatedVND: 38000, calories: 540, proteinGrams: 36, carbGrams: 64, fatGrams: 14,
            ingredients: [
                ("Cá diêu hồng / cá basa", "160g", .protein),
                ("Gạo trắng", "110g", .carbs),
                ("Rau muống tươi", "180g", .vegetables),
                ("Nước mắm & nước màu", "15ml", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Bún Bò Huế Ít Mỡ (Tô Tiêu Chuẩn)",
            mealSlot: "Trưa", estimatedVND: 48000, calories: 580, proteinGrams: 36, carbGrams: 66, fatGrams: 16,
            ingredients: [
                ("Bắp bò & giò nạc", "140g", .protein),
                ("Bún bò sợi to", "200g", .carbs),
                ("Rau muống bào & bắp chuối", "120g", .vegetables),
                ("Sả ớt & mắm ruốc", "15g", .pantry)
            ]
        )
    ]

    private static let dinnerPool: [BudgetDishOption] = [
        BudgetDishOption(
            name: "Gỏi Cuốn Tôm Thịt (4 Cuốn)",
            mealSlot: "Tối", estimatedVND: 32000, calories: 320, proteinGrams: 22, carbGrams: 40, fatGrams: 7,
            ingredients: [
                ("Tôm tươi & thịt nạc luộc", "120g", .protein),
                ("Bánh tráng & bún tươi", "100g", .carbs),
                ("Xà lách & rau thơm", "150g", .vegetables),
                ("Tương chấm đậu phộng", "20g", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Trứng Sốt Cà Chua, Đậu Hũ Non & Canh Cải",
            mealSlot: "Tối", estimatedVND: 26000, calories: 350, proteinGrams: 24, carbGrams: 26, fatGrams: 16,
            ingredients: [
                ("Trứng gà", "2 quả", .protein),
                ("Đậu hũ non", "1 hộp", .protein),
                ("Cà chua & rau cải ngọt", "200g", .vegetables)
            ]
        ),
        BudgetDishOption(
            name: "Thịt Bò Xào Nấm & Bông Cải Xanh",
            mealSlot: "Tối", estimatedVND: 45000, calories: 390, proteinGrams: 35, carbGrams: 22, fatGrams: 15,
            ingredients: [
                ("Thịt bò thăn", "130g", .protein),
                ("Bông cải xanh & nấm rơm", "200g", .vegetables),
                ("Tỏi & dầu hào ít muối", "15ml", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Canh Chua Cá Lóc & 1 Chén Cơm Nhỏ",
            mealSlot: "Tối", estimatedVND: 36000, calories: 420, proteinGrams: 31, carbGrams: 52, fatGrams: 9,
            ingredients: [
                ("Cá lóc phi lê", "140g", .protein),
                ("Gạo trắng", "70g", .carbs),
                ("Cà chua, thơm & đậu bắp", "180g", .vegetables),
                ("Me chua & ngò ôm", "15g", .pantry)
            ]
        ),
        BudgetDishOption(
            name: "Salad Ức Gà Trứng Luộc Sốt Mè Rang",
            mealSlot: "Tối", estimatedVND: 34000, calories: 360, proteinGrams: 38, carbGrams: 18, fatGrams: 14,
            ingredients: [
                ("Ức gà phi lê", "140g", .protein),
                ("Trứng gà", "1 quả", .protein),
                ("Xà lách, cà chua bi & dưa leo", "200g", .vegetables),
                ("Sốt mè rang", "15ml", .pantry)
            ]
        )
    ]

    public static func generateWeek(dailyBudgetVND: Int, goal: BudgetDietGoal) -> (days: [BudgetDayPlan], groceries: [GroceryChecklistItem]) {
        let dayNames = ["Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ Nhật"]
        var days: [BudgetDayPlan] = []
        var groceryCounts: [String: (category: GroceryCategory, occurrences: Int, unitSample: String)] = [:]

        for idx in 0..<7 {
            // Pick dishes that stay within dailyBudgetVND while rotating variety across 7 days
            let bCandidates = breakfastPool.filter { $0.estimatedVND <= Int(Double(dailyBudgetVND) * 0.38) }
            let lCandidates = lunchPool.filter { $0.estimatedVND <= Int(Double(dailyBudgetVND) * 0.48) }
            let dCandidates = dinnerPool.filter { $0.estimatedVND <= Int(Double(dailyBudgetVND) * 0.45) }

            let bList = bCandidates.isEmpty ? breakfastPool : bCandidates
            let lList = lCandidates.isEmpty ? lunchPool : lCandidates
            let dList = dCandidates.isEmpty ? dinnerPool : dCandidates

            var chosenB = bList[idx % bList.count]
            var chosenL = lList[(idx + (goal == .muscleGain ? 1 : 0)) % lList.count]
            var chosenD = dList[(idx + (goal == .fatLoss ? 0 : 2)) % dList.count]

            // Budget guard: if sum exceeds daily budget, swap to most economical dinner/breakfast
            if chosenB.estimatedVND + chosenL.estimatedVND + chosenD.estimatedVND > dailyBudgetVND {
                chosenB = bList.min(by: { $0.estimatedVND < $1.estimatedVND }) ?? chosenB
                chosenD = dList.min(by: { $0.estimatedVND < $1.estimatedVND }) ?? chosenD
            }

            let meals = [chosenB, chosenL, chosenD]
            days.append(BudgetDayPlan(id: idx + 1, dayLabel: dayNames[idx], meals: meals))

            for meal in meals {
                for ing in meal.ingredients {
                    let key = ing.name
                    if let existing = groceryCounts[key] {
                        groceryCounts[key] = (existing.category, existing.occurrences + 1, existing.unitSample)
                    } else {
                        groceryCounts[key] = (ing.category, 1, ing.quantity)
                    }
                }
            }
        }

        let groceries: [GroceryChecklistItem] = groceryCounts.map { key, val in
            GroceryChecklistItem(
                id: key,
                name: key,
                countSummary: val.occurrences > 1 ? "\(val.unitSample) × \(val.occurrences) bữa" : val.unitSample,
                category: val.category,
                isChecked: false
            )
        }
        .sorted { a, b in
            if a.category.rawValue != b.category.rawValue { return a.category.rawValue < b.category.rawValue }
            return a.name < b.name
        }

        return (days, groceries)
    }

    public static func formatVND(_ amount: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        return (formatter.string(from: NSNumber(value: amount)) ?? "\(amount)") + "đ"
    }
}

public struct BudgetMealPlanAndGroceryView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthGuard = HealthGuardStore.shared
    public var onLogDish: ((BudgetDishOption) -> Void)?

    @State private var dailyBudget: Double = 100_000
    @State private var selectedGoal: BudgetDietGoal = .fatLoss
    @State private var userNote: String = ""
    @State private var selectedTab: Int = 0
    @State private var selectedDayIndex: Int = 0
    @State private var days: [BudgetDayPlan] = []
    @State private var groceries: [GroceryChecklistItem] = []
    @State private var isGeneratingAI: Bool = false
    @State private var isAIGenerated: Bool = false

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(onLogDish: ((BudgetDishOption) -> Void)? = nil) {
        self.onLogDish = onLogDish
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(brandGradient).frame(width: 38, height: 38)
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Thực Đơn 7 Ngày & Đi Chợ")
                        .font(.system(size: 18.5, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text(isAIGenerated ? "✨ Đã tạo trực tiếp bởi AI · Khớp Health Guard" : "Thiết kế thực đơn theo ngân sách VNĐ bằng AI")
                        .font(.system(size: 11.5))
                        .foregroundColor(isAIGenerated ? Color(red: 0.10, green: 0.56, blue: 0.34) : AppColors.textSecondary)
                }
                Spacer()
                Button { dismiss() } label: {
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

            // Tab Switcher
            HStack(spacing: 6) {
                tabPill("Thực đơn 7 ngày", icon: "calendar", index: 0)
                tabPill("Đi chợ (\(groceries.filter(\.isChecked).count)/\(groceries.count))", icon: "checklist", index: 1)
            }
            .padding(4)
            .background(Color.white.opacity(0.92))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
            .padding(.horizontal, 18)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Budget, Goal & AI Prompt Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Ngân sách mỗi ngày")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)
                            Spacer()
                            Text(BudgetMealPlannerEngine.formatVND(Int(dailyBudget)))
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(Color(red: 0.10, green: 0.56, blue: 0.33))
                        }

                        Slider(value: $dailyBudget, in: 70_000...250_000, step: 10_000)
                            .tint(Color(red: 0.14, green: 0.64, blue: 0.38))

                        HStack(spacing: 8) {
                            ForEach(BudgetDietGoal.allCases) { g in
                                let active = selectedGoal == g
                                Button {
                                    selectedGoal = g
                                } label: {
                                    Text(g.title)
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(active ? .white : AppColors.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(active ? AnyView(brandGradient) : AnyView(Color(red: 0.94, green: 0.98, blue: 0.95)))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        TextField("Yêu cầu riêng cho AI (vd: thích cá, không cay, nấu nhanh 15p)...", text: $userNote)
                            .font(.system(size: 13))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                        Button {
                            #if canImport(UIKit)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            #endif
                            generateWithAI()
                        } label: {
                            HStack(spacing: 8) {
                                if isGeneratingAI {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "sparkles")
                                }
                                Text(isGeneratingAI ? "AI đang thiết kế thực đơn 7 ngày..." : "Tạo Thực Đơn 7 Ngày Bằng AI")
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                        .disabled(isGeneratingAI)

                        if !days.isEmpty {
                            let weekTotal = days.reduce(0) { $0 + $1.totalVND }
                            Text("Tổng dự kiến cả tuần: \(BudgetMealPlannerEngine.formatVND(weekTotal)) · TB \(BudgetMealPlannerEngine.formatVND(weekTotal / max(1, days.count)))/ngày")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                    if selectedTab == 0 {
                        mealPlanSection
                    } else {
                        groceryChecklistSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 26)
            }
        }
        .background {
            ZStack {
                Color(red: 0.96, green: 0.985, blue: 0.97)
                Image("botanical_wallpaper").resizable().scaledToFill().opacity(0.55)
            }
            .ignoresSafeArea()
        }
        .onAppear {
            if days.isEmpty {
                generateWithAI()
            }
        }
    }

    private func tabPill(_ title: String, icon: String, index: Int) -> some View {
        let active = selectedTab == index
        return Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
                selectedTab = index
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(title).font(.system(size: 13, weight: .bold))
            }
            .foregroundColor(active ? .white : AppColors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(active ? AnyView(brandGradient) : AnyView(Color.clear))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var mealPlanSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(days.enumerated()), id: \.element.id) { idx, day in
                        let active = selectedDayIndex == idx
                        Button {
                            selectedDayIndex = idx
                        } label: {
                            VStack(spacing: 2) {
                                Text(day.dayLabel)
                                    .font(.system(size: 12.5, weight: .bold))
                                Text("\(day.totalVND / 1000)k")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .opacity(0.85)
                            }
                            .foregroundColor(active ? .white : AppColors.textPrimary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(active ? AnyView(brandGradient) : AnyView(Color.white.opacity(0.95)))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(active ? Color.clear : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if selectedDayIndex < days.count {
                let day = days[selectedDayIndex]
                HStack {
                    Text("\(day.dayLabel): \(day.totalCalories) kcal · \(day.totalProtein)g đạm")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                    Text(BudgetMealPlannerEngine.formatVND(day.totalVND))
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Color(red: 0.10, green: 0.58, blue: 0.34))
                }
                .padding(.horizontal, 4)

                ForEach(day.meals, id: \.name) { meal in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(meal.mealSlot)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(Color(red: 0.10, green: 0.52, blue: 0.30))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Color(red: 0.90, green: 0.97, blue: 0.93))
                                .clipShape(Capsule())
                            Spacer()
                            Text(BudgetMealPlannerEngine.formatVND(meal.estimatedVND))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(red: 0.10, green: 0.56, blue: 0.34))
                        }

                        Text(meal.name)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        Text("\(meal.calories) kcal · Đạm \(meal.proteinGrams)g · Carb \(meal.carbGrams)g · Béo \(meal.fatGrams)g")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.textSecondary)

                        if let onLogDish {
                            Button {
                                onLogDish(meal)
                                dismiss()
                            } label: {
                                Text("+ Ghi nhận món này vào Nhật ký")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(Color(red: 0.10, green: 0.54, blue: 0.32))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.96))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                }
            }
        }
    }

    private var groceryChecklistSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(GroceryCategory.allCases) { category in
                let catItems = groceries.enumerated().filter { $0.element.category == category }
                if !catItems.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: category.icon)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(red: 0.12, green: 0.58, blue: 0.35))
                            Text(category.rawValue)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)
                        }

                        ForEach(catItems, id: \.element.id) { idx, item in
                            Button {
                                #if canImport(UIKit)
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                #endif
                                groceries[idx].isChecked.toggle()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(item.isChecked ? Color(red: 0.12, green: 0.60, blue: 0.36) : Color.gray.opacity(0.35))
                                    Text(item.name)
                                        .font(.system(size: 14, weight: .semibold))
                                        .strikethrough(item.isChecked)
                                        .foregroundColor(item.isChecked ? AppColors.textSecondary : AppColors.textPrimary)
                                    Spacer()
                                    Text(item.countSummary)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(AppColors.textSecondary)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                }
            }
        }
    }

    private func generateWithAI() {
        isGeneratingAI = true
        let budget = Int(dailyBudget)
        let goal = selectedGoal
        let note = userNote
        let profile = healthGuard.profile

        Task {
            let result = await NutriLensAPIClient.shared.generateAIBudgetMealPlan(
                dailyBudgetVND: budget,
                goal: goal,
                userNote: note,
                healthGuardProfile: profile
            )
            await MainActor.run {
                self.days = result.days
                self.groceries = result.groceries
                self.isAIGenerated = result.isAIGenerated
                self.selectedDayIndex = 0
                self.isGeneratingAI = false
            }
        }
    }
}
