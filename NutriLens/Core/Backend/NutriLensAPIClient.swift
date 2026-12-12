//
//  NutriLensAPIClient.swift
//  NutriLens
//
//  Dedicated FastAPI Backend client for NutriLens V2.0:
//  - Cloud OOD Vision Fallback (/api/v1/ai/recognize-ood)
//  - Natural-Language Meal Parser (/api/v1/ai/parse-meal)
//  - AI NutriCoach (/api/v1/coach/chat)
//  - Active Learning Feedback (/api/v1/feedback)
//  - Weight & BMI/TDEE Sync (/api/v1/weights)
//

import Foundation

public struct CloudNutritionEstimate: Codable, Equatable, Sendable {
    public let dishName: String
    public let canonicalSlug: String
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let portionGrams: Double
    public let confidence: Double
    public let source: String

    enum CodingKeys: String, CodingKey {
        case dishName = "dish_name"
        case canonicalSlug = "canonical_slug"
        case calories
        case proteinGrams = "protein_grams"
        case carbGrams = "carb_grams"
        case fatGrams = "fat_grams"
        case portionGrams = "portion_grams"
        case confidence
        case source
    }
}

public struct CoachChatReply: Codable, Equatable, Sendable {
    public let reply: String
    public let suggestedDishes: [String]
    public let remainingCalories: Int
    public let remainingProteinGrams: Int
    public let source: String

    enum CodingKeys: String, CodingKey {
        case reply
        case suggestedDishes = "suggested_dishes"
        case remainingCalories = "remaining_calories"
        case remainingProteinGrams = "remaining_protein_grams"
        case source
    }
}

public struct CoachNutritionContext: Codable, Sendable {
    public let consumedCalories: Double
    public let targetCalories: Double
    public let consumedProteinGrams: Double
    public let targetProteinGrams: Double
    public let consumedCarbGrams: Double
    public let targetCarbGrams: Double
    public let consumedFatGrams: Double
    public let targetFatGrams: Double
    public let waterMl: Int
    public let waterGoalMl: Int
    public let recentDishes: [String]

    enum CodingKeys: String, CodingKey {
        case consumedCalories = "consumed_calories"
        case targetCalories = "target_calories"
        case consumedProteinGrams = "consumed_protein_grams"
        case targetProteinGrams = "target_protein_grams"
        case consumedCarbGrams = "consumed_carb_grams"
        case targetCarbGrams = "target_carb_grams"
        case consumedFatGrams = "consumed_fat_grams"
        case targetFatGrams = "target_fat_grams"
        case waterMl = "water_ml"
        case waterGoalMl = "water_goal_ml"
        case recentDishes = "recent_dishes"
    }

    public init(
        consumedCalories: Double,
        targetCalories: Double,
        consumedProteinGrams: Double,
        targetProteinGrams: Double,
        consumedCarbGrams: Double,
        targetCarbGrams: Double,
        consumedFatGrams: Double,
        targetFatGrams: Double,
        waterMl: Int,
        waterGoalMl: Int,
        recentDishes: [String] = []
    ) {
        self.consumedCalories = consumedCalories
        self.targetCalories = targetCalories
        self.consumedProteinGrams = consumedProteinGrams
        self.targetProteinGrams = targetProteinGrams
        self.consumedCarbGrams = consumedCarbGrams
        self.targetCarbGrams = targetCarbGrams
        self.consumedFatGrams = consumedFatGrams
        self.targetFatGrams = targetFatGrams
        self.waterMl = waterMl
        self.waterGoalMl = waterGoalMl
        self.recentDishes = recentDishes
    }
}

public final class NutriLensAPIClient: @unchecked Sendable {
    public static let shared = NutriLensAPIClient()
    public static let baseURLStorageKey = "nutrilens.backend.base_url"
    public static let cloudOODFallbackKey = "nutrilens.ai.cloud_ood_fallback_enabled"

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public var baseURLString: String {
        if let stored = UserDefaults.standard.string(forKey: Self.baseURLStorageKey), !stored.isEmpty {
            return stored
        }
        if let plistURL = Bundle.main.object(forInfoDictionaryKey: "NUTRILENS_API_BASE_URL") as? String, !plistURL.isEmpty {
            return plistURL
        }
        return "http://127.0.0.1:8000"
    }

    public var isCloudOODFallbackEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.cloudOODFallbackKey) as? Bool ?? false
    }

    private func makeRequest(path: String, method: String = "POST", body: Data? = nil, bearerToken: String? = nil) throws -> URLRequest {
        guard let url = URL(string: baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + path) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        return request
    }

    // MARK: - 1. Cloud OOD Vision Fallback

    private struct OODRequestBody: Encodable {
        let image_base64: String
        let hint_label: String?
        let locale: String
    }

    private struct OODResponseBody: Decodable {
        let status: String
        let result: CloudNutritionEstimate
    }

    public func recognizeOODDish(jpegData: Data, hintLabel: String? = nil, bearerToken: String? = nil) async -> CloudNutritionEstimate? {
        guard isCloudOODFallbackEnabled else { return nil }
        do {
            let payload = OODRequestBody(image_base64: jpegData.base64EncodedString(), hint_label: hintLabel, locale: "vi")
            let req = try makeRequest(path: "/api/v1/ai/recognize-ood", body: JSONEncoder().encode(payload), bearerToken: bearerToken)
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
            return try JSONDecoder().decode(OODResponseBody.self, from: data).result
        } catch {
            return nil
        }
    }

    // MARK: - 2. Natural-Language Meal Parser (Online with Offline Vietnamese Fallback)

    private struct ParseMealRequestBody: Encodable {
        let text: String
    }

    private struct ParseMealResponseBody: Decodable {
        let status: String
        let items: [CloudNutritionEstimate]
    }

    public func parseMealText(_ text: String, bearerToken: String? = nil) async -> [CloudNutritionEstimate] {
        do {
            let req = try makeRequest(path: "/api/v1/ai/parse-meal", body: JSONEncoder().encode(ParseMealRequestBody(text: text)), bearerToken: bearerToken)
            let (data, response) = try await session.data(for: req)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                let decoded = try JSONDecoder().decode(ParseMealResponseBody.self, from: data)
                if !decoded.items.isEmpty {
                    return decoded.items
                }
            }
        } catch {
            // Fall through to offline Vietnamese parser
        }
        return Self.parseMealTextOffline(text)
    }

    public static func parseMealTextOffline(_ text: String) -> [CloudNutritionEstimate] {
        let clauses = text
            .lowercased()
            .replacingOccurrences(of: " và ", with: ",")
            .replacingOccurrences(of: " + ", with: ",")
            .components(separatedBy: CharacterSet(charactersIn: ",;\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let catalog: [([String], String, String, Double, Double, Double, Double, Double)] = [
            (["phở", "pho"], "Phở Bò Tái", "pho", 430, 26, 52, 12, 450),
            (["cơm tấm", "com tam"], "Cơm Tấm Sườn Bì Chả", "com_tam", 620, 32, 74, 21, 400),
            (["bánh mì", "banh mi"], "Bánh Mì Thịt Nguội", "banh_mi", 390, 17, 48, 14, 180),
            (["bún bò", "bun bo"], "Bún Bò Huế", "bun_bo_hue", 510, 29, 56, 18, 480),
            (["gỏi cuốn", "goi cuon"], "Gỏi Cuốn Tôm Thịt", "goi_cuon", 190, 14, 24, 4, 160),
            (["trà sữa", "tra sua"], "Trà Sữa Trân Châu", "tra_sua", 380, 4, 68, 10, 500),
            (["cà phê sữa", "ca phe sua", "cafe sua"], "Cà Phê Sữa Đá", "ca_phe_sua_da", 160, 3, 24, 6, 220),
            (["cháo lòng", "chao long"], "Cháo Lòng Nóng", "chao_long", 340, 22, 42, 9, 400),
            (["bún thịt nướng", "bún chả"], "Bún Thịt Nướng", "bun_thit_nuong", 490, 26, 60, 15, 420),
            (["bún đậu", "bun dau"], "Bún Đậu Mắm Tôm", "bun_dau_mam_tom", 640, 28, 65, 29, 450),
            (["ức gà", "uc ga"], "Ức Gà Áp Chảo", "uc_ga", 240, 42, 2, 6, 180),
            (["trứng", "trung"], "Trứng Ốp La", "trung_op_la", 155, 11, 1, 12, 100),
            (["cơm trắng", "chén cơm"], "Cơm Trắng", "com_trang", 200, 4, 44, 0.5, 150)
        ]

        var results: [CloudNutritionEstimate] = []
        for clause in clauses {
            let qty = extractQuantity(from: clause)
            if let match = catalog.first(where: { entry in entry.0.contains(where: { clause.contains($0) }) }) {
                results.append(CloudNutritionEstimate(
                    dishName: qty == 1 ? match.1 : "\(match.1) (x\(String(format: "%g", qty)))",
                    canonicalSlug: match.2,
                    calories: (match.3 * qty).rounded(),
                    proteinGrams: (match.4 * qty).rounded(),
                    carbGrams: (match.5 * qty).rounded(),
                    fatGrams: (match.6 * qty).rounded(),
                    portionGrams: (match.7 * qty).rounded(),
                    confidence: 0.88,
                    source: "offline_vietnamese_nlp"
                ))
            }
        }
        return results
    }

    private static func extractQuantity(from text: String) -> Double {
        let tokens = text.components(separatedBy: .whitespaces)
        for token in tokens {
            if let val = Double(token.replacingOccurrences(of: ",", with: ".")), val > 0, val <= 10 {
                return val
            }
        }
        return 1.0
    }

    // MARK: - 3. AI NutriCoach (Online with Offline Macro-Gap Fallback)

    private struct CoachRequestBody: Encodable {
        let message: String
        let context: CoachNutritionContext
    }

    public func askCoach(message: String, context: CoachNutritionContext, bearerToken: String? = nil) async -> CoachChatReply {
        do {
            let payload = CoachRequestBody(message: message, context: context)
            let req = try makeRequest(path: "/api/v1/coach/chat", body: JSONEncoder().encode(payload), bearerToken: bearerToken)
            let (data, response) = try await session.data(for: req)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                return try JSONDecoder().decode(CoachChatReply.self, from: data)
            }
        } catch {
            // Fall through to offline NutriCoach engine
        }
        return Self.offlineCoachReply(context: context)
    }

    public static func offlineCoachReply(context: CoachNutritionContext) -> CoachChatReply {
        let remCal = max(0, Int((context.targetCalories - context.consumedCalories).rounded()))
        let remPro = max(0, Int((context.targetProteinGrams - context.consumedProteinGrams).rounded()))
        let remWater = max(0, context.waterGoalMl - context.waterMl)

        var lines: [String] = [
            "Hôm nay bạn đã nạp \(Int(context.consumedCalories))/\(Int(context.targetCalories)) kcal (còn \(remCal) kcal) và \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g đạm."
        ]
        let suggestions: [String]
        if remCal <= 300 {
            lines.append("Năng lượng hôm nay gần đạt ngưỡng mục tiêu — nên chọn món nhẹ, ít dầu mỡ.")
            suggestions = ["Gỏi Cuốn Tôm Thịt (190 kcal)", "Salad Ức Gà (260 kcal)"]
        } else if remPro >= 25 {
            lines.append("Bạn đang thiếu khoảng \(remPro)g đạm — nên bổ sung nhóm đạm nạc vào bữa kế tiếp.")
            suggestions = ["Ức Gà Áp Chảo (240 kcal · 42g đạm)", "Phở Bò Tái (430 kcal · 26g đạm)", "Bún Bò Huế (510 kcal · 29g đạm)"]
        } else {
            lines.append("Tỷ lệ dinh dưỡng hiện tại khá cân bằng, tiếp tục duy trì rau xanh và uống đủ nước.")
            suggestions = ["Bánh Mì Thịt Nguội (390 kcal)", "Cháo Lòng Nóng (340 kcal)"]
        }
        if remWater >= 400 {
            lines.append("Gợi ý uống thêm khoảng \(remWater) ml nước nữa nhé.")
        }

        return CoachChatReply(
            reply: lines.joined(separator: " "),
            suggestedDishes: suggestions,
            remainingCalories: remCal,
            remainingProteinGrams: remPro,
            source: "offline_nutricoach"
        )
    }

    // MARK: - 4. Active Learning Feedback

    private struct FeedbackRequestBody: Encodable {
        let predicted_slug: String
        let corrected_slug: String
        let detector_confidence: Double
        let classifier_confidence: Double
        let model_version: String
    }

    public func submitAIFeedback(
        predictedSlug: String,
        correctedSlug: String,
        detectorConfidence: Double,
        classifierConfidence: Double,
        modelVersion: String = "detector_v2_sahi",
        bearerToken: String? = nil
    ) async {
        guard predictedSlug != correctedSlug else { return }
        let payload = FeedbackRequestBody(
            predicted_slug: predictedSlug,
            corrected_slug: correctedSlug,
            detector_confidence: detectorConfidence,
            classifier_confidence: classifierConfidence,
            model_version: modelVersion
        )
        guard let req = try? makeRequest(path: "/api/v1/feedback", body: JSONEncoder().encode(payload), bearerToken: bearerToken) else { return }
        _ = try? await session.data(for: req)
    }

    // MARK: - 5. Weight Log Sync (/api/v1/weights -> Supabase weight_logs)

    private struct WeightLogRequestBody: Encodable {
        let weight_kg: Double
        let height_cm: Double
        let note: String?
    }

    public func syncWeightLog(weightKg: Double, heightCm: Double, note: String? = nil, bearerToken: String? = nil) async {
        let payload = WeightLogRequestBody(weight_kg: weightKg, height_cm: heightCm, note: note)
        guard let req = try? makeRequest(path: "/api/v1/weights", body: JSONEncoder().encode(payload), bearerToken: bearerToken) else { return }
        _ = try? await session.data(for: req)
    }
}
