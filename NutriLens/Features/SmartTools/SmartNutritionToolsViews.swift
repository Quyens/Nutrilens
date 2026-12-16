//
//  SmartNutritionToolsViews.swift
//  NutriLens
//
//  V3.0 Standout Tools:
//  1. MenuScannerView (Apple Vision vi-VN OCR + Health Guard Ranked Menu)
//  2. FridgeChefView (Fridge-to-Table Vietnamese Recipe Recommender)
//  3. FoodComparisonView (Side-by-Side Smart Food Swap)
//

import PhotosUI
import SwiftUI

// MARK: - 1. Menu Scanner AI (OCR + Health Guard Ranking)

public struct RankedMenuItem: Identifiable, Equatable {
    public let id: String
    public let dish: VietnameseDishProfile
    public let evaluation: MealHealthEvaluation
}

public enum MenuOCRAnalyzer {
    public static func analyzeMenuText(
        _ rawText: String,
        remainingCalories: Double,
        profile: HealthGuardProfile
    ) -> [RankedMenuItem] {
        let normalized = rawText.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        var matched: [VietnameseDishProfile] = []
        var seenIDs: Set<String> = []

        for dish in VietnameseNutritionDatabase.dishes {
            let vnNorm = dish.vietnameseName.folding(options: .diacriticInsensitive, locale: .current).lowercased()
            let hit = normalized.contains(vnNorm) || dish.keywords.contains(where: { kw in
                let kwNorm = kw.folding(options: .diacriticInsensitive, locale: .current).lowercased()
                return kwNorm.count >= 4 && normalized.contains(kwNorm)
            })
            if hit && !seenIDs.contains(dish.id) {
                seenIDs.insert(dish.id)
                matched.append(dish)
            }
        }

        return matched.map { dish in
            let eval = HealthGuardEngine.evaluate(
                dishName: dish.vietnameseName,
                calories: dish.caloriesPerServing,
                proteinGrams: dish.proteinPerServing,
                carbGrams: dish.carbPerServing,
                fatGrams: dish.fatPerServing,
                fiberGrams: dish.fiberPerServing,
                remainingCalories: remainingCalories,
                profile: profile
            )
            return RankedMenuItem(id: dish.id, dish: dish, evaluation: eval)
        }
        .sorted { $0.evaluation.score > $1.evaluation.score }
    }
}

public struct MenuScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthGuard = HealthGuardStore.shared

    public let remainingCalories: Double
    public var onLogDish: ((VietnameseDishProfile) -> Void)?

    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showingCameraPicker: Bool = false
    @State private var isAnalyzing: Bool = false
    @State private var rawMenuText: String = ""
    @State private var rankedItems: [RankedMenuItem] = []
    @State private var errorMessage: String? = nil

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(remainingCalories: Double, onLogDish: ((VietnameseDishProfile) -> Void)? = nil) {
        self.remainingCalories = remainingCalories
        self.onLogDish = onLogDish
    }

    public var body: some View {
        VStack(spacing: 0) {
            toolHeader(
                icon: "menucard.fill",
                title: "Quét Thực Đơn Quán",
                subtitle: "Apple Vision OCR · Xếp hạng theo Health Guard & Calo còn lại",
                onClose: { dismiss() }
            )

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Chụp hoặc chọn ảnh thực đơn quán ăn")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)
                        Text("Hệ thống đọc tên món tiếng Việt trên thực đơn, chấm điểm 0–100 theo hồ sơ Health Guard và ngân sách còn lại (\(Int(max(0, remainingCalories))) kcal).")
                            .font(.system(size: 12.5))
                            .foregroundColor(AppColors.textSecondary)

                        HStack(spacing: 10) {
                            Button {
                                #if canImport(UIKit)
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    showingCameraPicker = true
                                } else {
                                    errorMessage = "Camera chỉ hoạt động trên iPhone thật. Trên Simulator bạn dùng nút Thư viện hoặc Thực đơn mẫu nhé."
                                }
                                #endif
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "camera.fill")
                                    Text("Chụp Thực Đơn")
                                }
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(brandGradient)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                HStack(spacing: 6) {
                                    Image(systemName: "photo.on.rectangle")
                                    Text("Thư viện")
                                }
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.30))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                        }

                        Button {
                            let sampleMenu = """
                            THỰC ĐƠN QUÁN VIỆT HÔM NAY
                            1. Phở Bò Tái Nạm - 55k
                            2. Cơm Tấm Sườn Bì Chả - 50k
                            3. Gỏi Cuốn Tôm Thịt - 35k
                            4. Bún Bò Huế Cay Nồng - 55k
                            5. Bánh Mì Thịt Nguội - 30k
                            6. Bánh Bèo Chén Miền Trung - 30k
                            """
                            rawMenuText = sampleMenu
                            rankedItems = MenuOCRAnalyzer.analyzeMenuText(
                                sampleMenu,
                                remainingCalories: remainingCalories,
                                profile: healthGuard.profile
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                Text("Thử quét Thực Đơn Quán Việt mẫu")
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.30))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                    if isAnalyzing {
                        HStack(spacing: 10) {
                            ProgressView().tint(AppColors.primary)
                            Text("Apple Vision OCR đang đọc thực đơn...")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(Color.white.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 13))
                            .foregroundColor(.red)
                            .padding(12)
                            .background(Color.red.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if !rankedItems.isEmpty {
                        Text("Xếp hạng món trên thực đơn (\(rankedItems.count) món)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        ForEach(rankedItems) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(item.evaluation.grade.emoji) \(item.dish.vietnameseName)")
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(AppColors.textPrimary)
                                        Text("\(Int(item.dish.caloriesPerServing)) kcal · Đạm \(Int(item.dish.proteinPerServing))g · Carb \(Int(item.dish.carbPerServing))g · Béo \(Int(item.dish.fatPerServing))g")
                                            .font(.system(size: 12))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                    Spacer()
                                    Text("\(item.evaluation.score)/100")
                                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(item.evaluation.grade.color)
                                        .clipShape(Capsule())
                                }

                                if let firstWarning = (item.evaluation.allergenAlerts + item.evaluation.warnings).first {
                                    Text("⚠️ \(firstWarning)")
                                        .font(.system(size: 12))
                                        .foregroundColor(Color(red: 0.78, green: 0.18, blue: 0.20))
                                } else if let tip = item.evaluation.tips.first {
                                    Text("✓ \(tip)")
                                        .font(.system(size: 12))
                                        .foregroundColor(Color(red: 0.12, green: 0.50, blue: 0.30))
                                }

                                if let onLogDish {
                                    Button {
                                        onLogDish(item.dish)
                                        dismiss()
                                    } label: {
                                        Text("+ Chọn món này vào Nhật ký")
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundColor(Color(red: 0.10, green: 0.55, blue: 0.32))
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
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(item.evaluation.grade.color.opacity(0.32), lineWidth: 1.2))
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .background(botanicalSheetBackground)
        #if canImport(UIKit)
        .fullScreenCover(isPresented: $showingCameraPicker) {
            DirectCameraCaptureSheet { capturedImage in
                Task { await analyzeUIImage(capturedImage) }
            }
            .ignoresSafeArea()
        }
        #endif
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task { await analyzePhoto(item) }
        }
    }

    private func analyzeUIImage(_ uiImage: UIImage) async {
        await MainActor.run {
            isAnalyzing = true
            errorMessage = nil
        }
        do {
            let text = try await NutritionLabelOCRParser.recognizeText(from: uiImage)
            let ranked = MenuOCRAnalyzer.analyzeMenuText(text, remainingCalories: remainingCalories, profile: healthGuard.profile)
            await MainActor.run {
                rawMenuText = text
                rankedItems = ranked
                if ranked.isEmpty {
                    errorMessage = "OCR đã đọc văn bản nhưng chưa khớp món Việt nào trong danh mục 30+ món. Hãy chụp gần và rõ tên món hơn!"
                }
                isAnalyzing = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Lỗi quét thực đơn: \(error.localizedDescription)"
                isAnalyzing = false
            }
        }
    }

    private func analyzePhoto(_ item: PhotosPickerItem) async {
        await MainActor.run {
            isAnalyzing = true
            errorMessage = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else {
                await MainActor.run {
                    errorMessage = "Không đọc được ảnh thực đơn."
                    isAnalyzing = false
                }
                return
            }
            let text = try await NutritionLabelOCRParser.recognizeText(from: uiImage)
            let ranked = MenuOCRAnalyzer.analyzeMenuText(text, remainingCalories: remainingCalories, profile: healthGuard.profile)
            await MainActor.run {
                rawMenuText = text
                rankedItems = ranked
                if ranked.isEmpty {
                    errorMessage = "OCR đã đọc văn bản nhưng chưa khớp món Việt nào trong danh mục 30+ món. Hãy thử chụp rõ tên món hơn!"
                }
                isAnalyzing = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Lỗi quét thực đơn: \(error.localizedDescription)"
                isAnalyzing = false
            }
        }
    }
}

// MARK: - 2. Fridge-to-Table AI Chef

public struct FridgeRecipe: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let requiredIngredients: [String]
    public let cookMinutes: Int
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let steps: [String]
}

public enum FridgeChefEngine {
    public static let availableIngredients: [String] = [
        "Trứng", "Ức gà", "Thịt bò", "Thịt heo", "Tôm", "Cá",
        "Đậu hũ", "Cà chua", "Rau cải", "Cơm nguội", "Bún/Phở", "Nấm", "Bánh mì"
    ]

    public static let recipes: [FridgeRecipe] = [
        FridgeRecipe(
            id: "r_uc_ga_ap_chao_rau",
            title: "Ức Gà Áp Chảo & Rau Cải Luộc",
            requiredIngredients: ["Ức gà", "Rau cải"],
            cookMinutes: 15,
            calories: 310, proteinGrams: 44, carbGrams: 12, fatGrams: 8,
            steps: [
                "Ướp 160g ức gà với tiêu, tỏi băm và 1/2 thìa nước mắm trong 5 phút.",
                "Áp chảo lửa vừa 4 phút mỗi mặt bằng 1 thìa nhỏ dầu ô liu.",
                "Luộc nhanh 150g rau cải xanh ăn kèm giúp tăng chất xơ và no lâu."
            ]
        ),
        FridgeRecipe(
            id: "r_trung_sot_ca_chua",
            title: "Trứng Sốt Cà Chua & Đậu Hũ Non",
            requiredIngredients: ["Trứng", "Cà chua", "Đậu hũ"],
            cookMinutes: 10,
            calories: 285, proteinGrams: 22, carbGrams: 14, fatGrams: 15,
            steps: [
                "Xào chín 2 quả cà chua băm với chút hành tỏi.",
                "Cho đậu hũ cắt khối và 2 quả trứng đánh tan vào đảo nhẹ 3 phút.",
                "Nêm nhạt, rắc hành lá — giàu đạm, ít tinh bột, hợp bữa tối."
            ]
        ),
        FridgeRecipe(
            id: "r_bo_xao_nam_rau",
            title: "Thịt Bò Xào Nấm & Rau Cải",
            requiredIngredients: ["Thịt bò", "Nấm", "Rau cải"],
            cookMinutes: 12,
            calories: 360, proteinGrams: 34, carbGrams: 18, fatGrams: 14,
            steps: [
                "Thái mỏng 130g thịt bò nạc, ướp tỏi tiêu 5 phút.",
                "Xào nhanh bò trên lửa lớn 2 phút rồi trút ra đĩa.",
                "Xào nấm và rau cải 3 phút, đảo lại cùng thịt bò cho thấm vị."
            ]
        ),
        FridgeRecipe(
            id: "r_canh_tom_rau_cai",
            title: "Canh Tôm Tươi Rau Cải & Cơm Trắng",
            requiredIngredients: ["Tôm", "Rau cải", "Cơm nguội"],
            cookMinutes: 15,
            calories: 390, proteinGrams: 28, carbGrams: 52, fatGrams: 6,
            steps: [
                "Bóc vỏ 120g tôm, giã dập nhẹ rồi xào sơ với hành tím.",
                "Thêm 400ml nước đun sôi, thả rau cải vào nấu 2 phút.",
                "Ăn kèm 1 chén cơm (150g) — thanh mát, cực ít chất béo."
            ]
        ),
        FridgeRecipe(
            id: "r_banh_mi_trung_ca_chua",
            title: "Bánh Mì Trứng Ốp La & Salad Cà Chua",
            requiredIngredients: ["Bánh mì", "Trứng", "Cà chua"],
            cookMinutes: 8,
            calories: 375, proteinGrams: 18, carbGrams: 46, fatGrams: 13,
            steps: [
                "Chiên 2 trứng ốp la ít dầu trên chảo chống dính.",
                "Kẹp vào 1 ổ bánh mì giòn kèm cà chua thái lát và dưa leo.",
                "Bữa sáng gọn nhẹ dưới 400 kcal, đủ năng lượng làm việc."
            ]
        ),
        FridgeRecipe(
            id: "r_ca_hap_ca_chua",
            title: "Cá Hấp Cà Chua & Nấm Rơm",
            requiredIngredients: ["Cá", "Cà chua", "Nấm"],
            cookMinutes: 18,
            calories: 320, proteinGrams: 36, carbGrams: 14, fatGrams: 11,
            steps: [
                "Ướp 160g phi lê cá với gừng, tiêu và chút nước tương.",
                "Xếp cà chua, nấm rơm lên trên và hấp cách thủy 12–15 phút.",
                "Giàu Omega-3, rất tốt cho tim mạch và chế độ giảm mỡ."
            ]
        ),
        FridgeRecipe(
            id: "r_bun_thit_heo_rau",
            title: "Bún Thịt Heo Nạc Luộc & Rau Xanh",
            requiredIngredients: ["Bún/Phở", "Thịt heo", "Rau cải"],
            cookMinutes: 15,
            calories: 430, proteinGrams: 29, carbGrams: 54, fatGrams: 10,
            steps: [
                "Luộc chín 120g thịt heo nạc vai, thái lát mỏng.",
                "Trụng bún và rau xanh, chan nước mắm chua ngọt pha loãng.",
                "Cân bằng Carb – Đạm, nhẹ bụng cho bữa trưa."
            ]
        )
    ]

    public static func recommend(selectedIngredients: Set<String>, remainingCalories: Double) -> [(recipe: FridgeRecipe, matchCount: Int)] {
        guard !selectedIngredients.isEmpty else {
            return recipes.map { ($0, 0) }
        }
        return recipes
            .map { r in
                let hits = r.requiredIngredients.filter { selectedIngredients.contains($0) }.count
                return (r, hits)
            }
            .filter { $0.1 > 0 }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 > b.1 }
                return abs(a.0.calories - min(remainingCalories, 450)) < abs(b.0.calories - min(remainingCalories, 450))
            }
    }
}

public struct FridgeChefView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthGuard = HealthGuardStore.shared
    public let remainingCalories: Double
    public var onLogRecipe: ((FridgeRecipe) -> Void)?

    @State private var selectedIngredients: Set<String> = ["Trứng", "Cà chua", "Ức gà"]
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showingCamera: Bool = false
    @State private var capturedPreview: UIImage? = nil
    @State private var isAnalyzingPhoto: Bool = false
    @State private var aiDetectedIngredients: [String] = []
    @State private var aiRecipes: [FridgeRecipe] = []
    @State private var photoError: String? = nil

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(remainingCalories: Double, onLogRecipe: ((FridgeRecipe) -> Void)? = nil) {
        self.remainingCalories = remainingCalories
        self.onLogRecipe = onLogRecipe
    }

    public var body: some View {
        let localMatched = FridgeChefEngine.recommend(selectedIngredients: selectedIngredients, remainingCalories: remainingCalories)
        let displayRecipes: [(recipe: FridgeRecipe, subtitleTag: String)] = {
            if !aiRecipes.isEmpty {
                return aiRecipes.map { ($0, "✨ AI Vision gợi ý từ ảnh") }
            }
            return localMatched.map { ($0.recipe, "Khớp \($0.matchCount)/\($0.recipe.requiredIngredients.count) nguyên liệu") }
        }()

        VStack(spacing: 0) {
            toolHeader(
                icon: "refrigerator.fill",
                title: "Tủ Lạnh → Món Ngon",
                subtitle: "Chụp ảnh nguyên liệu · AI Vision gợi ý món Việt khớp \(Int(max(0, remainingCalories))) kcal",
                onClose: { dismiss() }
            )

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // 1. AI Vision Photo Capture Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Chụp ảnh nguyên liệu đang có trong bếp")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)
                        Text("AI Vision nhận diện toàn bộ thịt, cá, trứng, rau củ trong ảnh rồi đề xuất 3 món Việt nấu ngay khớp mục tiêu hôm nay.")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.textSecondary)

                        if let preview = capturedPreview {
                            Image(uiImage: preview)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 155)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        HStack(spacing: 10) {
                            Button {
                                #if canImport(UIKit)
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    showingCamera = true
                                } else {
                                    photoError = "Camera chỉ hoạt động trên iPhone thật. Hãy dùng nút Thư viện trên Simulator."
                                }
                                #endif
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "camera.fill")
                                    Text("Chụp Nguyên Liệu")
                                }
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(brandGradient)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(isAnalyzingPhoto)

                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                HStack(spacing: 6) {
                                    Image(systemName: "photo.on.rectangle")
                                    Text("Thư viện")
                                }
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.30))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                            .disabled(isAnalyzingPhoto)
                        }

                        if isAnalyzingPhoto {
                            HStack(spacing: 10) {
                                ProgressView().tint(AppColors.primary)
                                Text("AI Vision đang nhận diện nguyên liệu & lên công thức...")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Color(red: 0.10, green: 0.54, blue: 0.32))
                            }
                            .padding(.top, 4)
                        }

                        if let photoError {
                            Text(photoError)
                                .font(.system(size: 12.5))
                                .foregroundColor(.red)
                        }

                        if !aiDetectedIngredients.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("✨ AI nhận diện được (\(aiDetectedIngredients.count) nguyên liệu):")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(Color(red: 0.10, green: 0.52, blue: 0.30))
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(aiDetectedIngredients, id: \.self) { ing in
                                            Text(ing)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(brandGradient)
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                            }
                            .padding(.top, 2)
                        }
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                    // 2. Quick Manual Ingredient Picker (fallback / offline)
                    if aiRecipes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Hoặc chọn nhanh nguyên liệu có sẵn (\(selectedIngredients.count))")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                                ForEach(FridgeChefEngine.availableIngredients, id: \.self) { ing in
                                    let active = selectedIngredients.contains(ing)
                                    Button {
                                        if active { selectedIngredients.remove(ing) } else { selectedIngredients.insert(ing) }
                                    } label: {
                                        Text(ing)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundColor(active ? .white : AppColors.textPrimary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(active ? AnyView(brandGradient) : AnyView(Color(red: 0.94, green: 0.98, blue: 0.95)))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                    }

                    HStack {
                        Text(aiRecipes.isEmpty ? "Công thức gợi ý (\(displayRecipes.count))" : "✨ Công thức AI tạo riêng từ ảnh (\(displayRecipes.count))")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)
                        Spacer()
                        if !aiRecipes.isEmpty {
                            Button("Chọn tay") {
                                aiRecipes = []
                                aiDetectedIngredients = []
                                capturedPreview = nil
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(red: 0.12, green: 0.54, blue: 0.32))
                        }
                    }

                    ForEach(displayRecipes, id: \.recipe.id) { pair in
                        let r = pair.recipe
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(r.title)
                                    .font(.system(size: 15.5, weight: .bold))
                                    .foregroundColor(AppColors.textPrimary)
                                Spacer()
                                Text("\(Int(r.calories)) kcal")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(Color(red: 0.10, green: 0.58, blue: 0.34))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color(red: 0.90, green: 0.96, blue: 0.92))
                                    .clipShape(Capsule())
                            }

                            Text("⏱ \(r.cookMinutes) phút · Đạm \(Int(r.proteinGrams))g · Carb \(Int(r.carbGrams))g · Béo \(Int(r.fatGrams))g · \(pair.subtitleTag)")
                                .font(.system(size: 12))
                                .foregroundColor(AppColors.textSecondary)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(Array(r.steps.enumerated()), id: \.offset) { idx, step in
                                    Text("\(idx + 1). \(step)")
                                        .font(.system(size: 12.5))
                                        .foregroundColor(AppColors.textPrimary)
                                }
                            }
                            .padding(10)
                            .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            if let onLogRecipe {
                                Button {
                                    onLogRecipe(r)
                                    dismiss()
                                } label: {
                                    Text("+ Nấu món này & Ghi vào Nhật ký")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(brandGradient)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                            }
                        }
                        .padding(15)
                        .background(Color.white.opacity(0.96))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .background(botanicalSheetBackground)
        #if canImport(UIKit)
        .fullScreenCover(isPresented: $showingCamera) {
            DirectCameraCaptureSheet { img in
                Task { await analyzeFridgeImage(img) }
            }
            .ignoresSafeArea()
        }
        #endif
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await analyzeFridgeImage(img)
                }
            }
        }
    }

    private func analyzeFridgeImage(_ image: UIImage) async {
        // Resize down to max 720px for fast <1s upload to OpenRouter Vision
        let maxDim: CGFloat = 720
        let scale = min(1.0, maxDim / max(image.size.width, image.size.height))
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: targetSize)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.72) else { return }

        await MainActor.run {
            self.capturedPreview = image
            self.isAnalyzingPhoto = true
            self.photoError = nil
        }

        let profile = healthGuard.profile
        let result = await NutriLensAPIClient.shared.analyzeFridgePhotoWithAI(
            jpegData: jpeg,
            remainingCalories: remainingCalories,
            healthGuardProfile: profile
        )

        await MainActor.run {
            self.isAnalyzingPhoto = false
            if result.isAIGenerated && !result.recipes.isEmpty {
                self.aiDetectedIngredients = result.detectedIngredients
                self.aiRecipes = result.recipes
            } else {
                self.photoError = "Chưa phân tích được ảnh lúc này (kiểm tra mạng hoặc chụp rõ nguyên liệu hơn)."
            }
        }
    }
}

// MARK: - 3. AI Smart Food Comparison ("So Sánh Bất Kỳ 2 Món Ăn")

public struct FoodComparisonView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthGuard = HealthGuardStore.shared

    public let remainingCalories: Double
    public var onLogComparedDish: ((NutriLensAPIClient.AIComparedDish) -> Void)?

    @State private var dishAInput: String = "Phở Bò Tái"
    @State private var dishBInput: String = "Cơm Tấm Sườn Bì Chả"
    @State private var isAnalyzing: Bool = false
    @State private var comparison: NutriLensAPIClient.AIFoodComparisonResult? = nil

    private let quickPairs: [(String, String)] = [
        ("Phở Bò Tái", "Cơm Tấm Sườn"),
        ("Trà Sữa Trân Châu", "Matcha Latte Ít Đường"),
        ("Bún Đậu Mắm Tôm", "Gỏi Cuốn Tôm Thịt"),
        ("Bánh Mì Thịt", "Xôi Gà Xé")
    ]

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(
        remainingCalories: Double,
        onLogComparedDish: ((NutriLensAPIClient.AIComparedDish) -> Void)? = nil
    ) {
        self.remainingCalories = remainingCalories
        self.onLogComparedDish = onLogComparedDish
    }

    public var body: some View {
        VStack(spacing: 0) {
            toolHeader(
                icon: "arrow.left.arrow.right.circle.fill",
                title: "AI So Sánh 2 Món Ăn",
                subtitle: "Nhập bất kỳ 2 món nào · AI phân tích & chọn món tối ưu",
                onClose: { dismiss() }
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Input Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Nhập tên 2 món bạn đang phân vân")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        HStack(spacing: 8) {
                            TextField("Món A (vd: Trà sữa...)", text: $dishAInput)
                                .font(.system(size: 13.5, weight: .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 11)
                                .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                            Text("VS")
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                .foregroundColor(Color(red: 0.10, green: 0.56, blue: 0.34))

                            TextField("Món B (vd: Cà phê sữa...)", text: $dishBInput)
                                .font(.system(size: 13.5, weight: .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 11)
                                .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(quickPairs, id: \.0) { pair in
                                    Button {
                                        dishAInput = pair.0
                                        dishBInput = pair.1
                                        runAIComparison()
                                    } label: {
                                        Text("\(pair.0) vs \(pair.1)")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(red: 0.10, green: 0.48, blue: 0.29))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isAnalyzing)
                                }
                            }
                        }

                        Button {
                            #if canImport(UIKit)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            #endif
                            runAIComparison()
                        } label: {
                            HStack(spacing: 8) {
                                if isAnalyzing {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "sparkles")
                                }
                                Text(isAnalyzing ? "AI đang phân tích 2 món..." : "So Sánh & Phân Tích Bằng AI")
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                        .disabled(isAnalyzing || dishAInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || dishBInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                    if let res = comparison {
                        let left = res.left
                        let right = res.right
                        let winner = res.winnerIsLeft ? left : right

                        // Score Header Cards
                        HStack(spacing: 10) {
                            scoreCard(dish: left, isWinner: res.winnerIsLeft)
                            scoreCard(dish: right, isWinner: !res.winnerIsLeft)
                        }

                        // Metric Comparison Card
                        VStack(spacing: 12) {
                            compareRow("Năng lượng", leftVal: left.calories, rightVal: right.calories, unit: "kcal", lowerIsBetter: true)
                            compareRow("Chất đạm (Protein)", leftVal: left.proteinGrams, rightVal: right.proteinGrams, unit: "g", lowerIsBetter: false)
                            compareRow("Tinh bột (Carb)", leftVal: left.carbGrams, rightVal: right.carbGrams, unit: "g", lowerIsBetter: true)
                            compareRow("Chất béo (Fat)", leftVal: left.fatGrams, rightVal: right.fatGrams, unit: "g", lowerIsBetter: true)
                            compareRow("Chất xơ (Fiber)", leftVal: left.fiberGrams, rightVal: right.fiberGrams, unit: "g", lowerIsBetter: false)
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.96))
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                        // AI Verdict & Healthy Tip
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("🏆 AI Khuyên Chọn: \(winner.name)")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.30))
                                Spacer()
                                if res.isAIGenerated {
                                    Text("AI Live")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(brandGradient)
                                        .clipShape(Capsule())
                                }
                            }

                            Text(res.analysis)
                                .font(.system(size: 13.5))
                                .foregroundColor(AppColors.textPrimary)
                                .lineSpacing(2.5)

                            Text("💡 Mẹo: \(res.tip)")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Color(red: 0.12, green: 0.48, blue: 0.30))

                            if let onLogComparedDish {
                                Button {
                                    onLogComparedDish(winner)
                                    dismiss()
                                } label: {
                                    Text("Ghi nhận \"\(winner.name)\" vào Nhật ký (\(Int(winner.calories)) kcal)")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(brandGradient)
                                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding(16)
                        .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color(red: 0.78, green: 0.90, blue: 0.82), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .background(botanicalSheetBackground)
        .onAppear {
            if comparison == nil {
                runAIComparison()
            }
        }
    }

    private func scoreCard(dish: NutriLensAPIClient.AIComparedDish, isWinner: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(isWinner ? "🏆 Tốt hơn" : "Đối thủ")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(isWinner ? Color(red: 0.10, green: 0.56, blue: 0.34) : AppColors.textSecondary)
                Spacer()
                Text("\(dish.score)đ")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(isWinner ? Color(red: 0.12, green: 0.60, blue: 0.36) : Color.gray.opacity(0.55))
                    .clipShape(Capsule())
            }
            Text(dish.name)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(AppColors.textPrimary)
                .lineLimit(2)
            Text("\(Int(dish.calories)) kcal · \(Int(dish.servingGrams))g")
                .font(.system(size: 11.5))
                .foregroundColor(AppColors.textSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isWinner ? Color(red: 0.16, green: 0.64, blue: 0.38) : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: isWinner ? 1.5 : 1)
        )
    }

    private func runAIComparison() {
        let a = dishAInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = dishBInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !a.isEmpty, !b.isEmpty else { return }
        isAnalyzing = true
        let profile = healthGuard.profile
        Task {
            let result = await NutriLensAPIClient.shared.compareDishesWithAI(
                dishA: a,
                dishB: b,
                remainingCalories: remainingCalories,
                healthGuardProfile: profile
            )
            await MainActor.run {
                self.comparison = result
                self.isAnalyzing = false
            }
        }
    }

    private func compareRow(_ label: String, leftVal: Double, rightVal: Double, unit: String, lowerIsBetter: Bool) -> some View {
        let maxV = max(leftVal, rightVal, 1)
        let leftWins = lowerIsBetter ? (leftVal <= rightVal) : (leftVal >= rightVal)
        return VStack(spacing: 4) {
            HStack {
                Text("\(Int(leftVal)) \(unit)")
                    .font(.system(size: 13, weight: leftWins ? .bold : .medium))
                    .foregroundColor(leftWins ? Color(red: 0.10, green: 0.58, blue: 0.34) : AppColors.textSecondary)
                Spacer()
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AppColors.textPrimary)
                Spacer()
                Text("\(Int(rightVal)) \(unit)")
                    .font(.system(size: 13, weight: !leftWins ? .bold : .medium))
                    .foregroundColor(!leftWins ? Color(red: 0.10, green: 0.58, blue: 0.34) : AppColors.textSecondary)
            }
            HStack(spacing: 6) {
                GeometryReader { g in
                    ZStack(alignment: .trailing) {
                        Capsule().fill(Color.gray.opacity(0.12))
                        Capsule()
                            .fill(leftWins ? Color(red: 0.18, green: 0.68, blue: 0.40) : Color.gray.opacity(0.35))
                            .frame(width: g.size.width * CGFloat(leftVal / maxV))
                    }
                }
                .frame(height: 8)

                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.gray.opacity(0.12))
                        Capsule()
                            .fill(!leftWins ? Color(red: 0.18, green: 0.68, blue: 0.40) : Color.gray.opacity(0.35))
                            .frame(width: g.size.width * CGFloat(rightVal / maxV))
                    }
                }
                .frame(height: 8)
            }
        }
    }
}

// MARK: - Shared Botanical Header & Background Helpers

private func toolHeader(icon: String, title: String, subtitle: String, onClose: @escaping () -> Void) -> some View {
    let grad = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    return HStack(spacing: 10) {
        ZStack {
            Circle().fill(grad).frame(width: 38, height: 38)
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
        }
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundColor(AppColors.textPrimary)
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(AppColors.textSecondary)
                .lineLimit(1)
        }
        Spacer()
        Button(action: onClose) {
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
}

private var botanicalSheetBackground: some View {
    ZStack {
        Color(red: 0.96, green: 0.985, blue: 0.97)
        Image("botanical_wallpaper").resizable().scaledToFill().opacity(0.55)
    }
    .ignoresSafeArea()
}


#if canImport(UIKit)
public struct DirectCameraCaptureSheet: UIViewControllerRepresentable {
    public var onImageCaptured: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    public init(onImageCaptured: @escaping (UIImage) -> Void) {
        self.onImageCaptured = onImageCaptured
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onImageCaptured: onImageCaptured, dismiss: dismiss)
    }

    public func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    public final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let onImageCaptured: (UIImage) -> Void
        private let dismiss: DismissAction

        init(onImageCaptured: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onImageCaptured = onImageCaptured
            self.dismiss = dismiss
        }

        public func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onImageCaptured(image)
            }
            dismiss()
        }

        public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}
#endif
