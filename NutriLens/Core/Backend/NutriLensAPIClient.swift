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

    /// Private developer-side OpenRouter key injected via gitignored `Secrets.local.xcconfig` -> Info.plist.
    /// Allows standalone iPhone builds to call OpenRouter AI directly anywhere over 4G/Wi-Fi without a Mac backend.
    private var privateOpenRouterAPIKey: String {
        if let envKey = ProcessInfo.processInfo.environment["OPENROUTER_API_KEY"],
           !envKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return envKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let plistKey = Bundle.main.object(forInfoDictionaryKey: "OPENROUTER_API_KEY") as? String,
           !plistKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !plistKey.hasPrefix("$(") {
            return plistKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return ""
    }

    /// Private developer-side Gemini key (read only from Xcode Scheme env or Info.plist, never exposed in UI).
    /// Recommended production path: keep GEMINI_API_KEY exclusively in `backend/.env` on the FastAPI server.
    private var privateGeminiAPIKey: String {
        if let envKey = ProcessInfo.processInfo.environment["GEMINI_API_KEY"],
           !envKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return envKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let plistKey = Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String,
           !plistKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !plistKey.hasPrefix("$(") {
            return plistKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return ""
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

    // MARK: - 3. AI NutriCoach (Direct Gemini Live -> FastAPI Backend -> Intent-Aware On-Device Coach)

    private struct CoachRequestBody: Encodable {
        let message: String
        let context: CoachNutritionContext
    }

    public func askCoach(
        message: String,
        context: CoachNutritionContext,
        history: [(isUser: Bool, text: String)] = [],
        bearerToken: String? = nil
    ) async -> CoachChatReply {
        // Tier 1: Direct OpenRouter API (works standalone on physical iPhone anywhere over 4G/Wi-Fi, no Mac backend needed)
        if !privateOpenRouterAPIKey.isEmpty,
           let openRouterReply = await askOpenRouterDirect(message: message, context: context, history: history) {
            return openRouterReply
        }

        // Tier 2: Dedicated FastAPI Backend (when running locally or deployed on cloud)
        do {
            let payload = CoachRequestBody(message: message, context: context)
            var req = try makeRequest(path: "/api/v1/coach/chat", body: JSONEncoder().encode(payload), bearerToken: bearerToken)
            req.timeoutInterval = 15.0
            let (data, response) = try await session.data(for: req)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                return try JSONDecoder().decode(CoachChatReply.self, from: data)
            }
        } catch {
            // Fall through to private Gemini key or on-device coach
        }

        // Tier 3: Direct Gemini API via private developer env/Info.plist (if configured locally)
        if !privateGeminiAPIKey.isEmpty,
           let liveReply = await askGeminiDirect(message: message, context: context, history: history) {
            return liveReply
        }

        // Tier 4: Intent-Aware On-Device Vietnamese Nutrition Coach
        return Self.offlineCoachReply(message: message, context: context)
    }

    private func askOpenRouterDirect(
        message: String,
        context: CoachNutritionContext,
        history: [(isUser: Bool, text: String)]
    ) async -> CoachChatReply? {
        let apiKey = privateOpenRouterAPIKey
        guard !apiKey.isEmpty,
              let url = URL(string: "https://openrouter.ai/api/v1/chat/completions") else {
            return nil
        }

        let remCal = max(0, Int((context.targetCalories - context.consumedCalories).rounded()))
        let remPro = max(0, Int((context.targetProteinGrams - context.consumedProteinGrams).rounded()))
        let recentText = context.recentDishes.isEmpty ? "Chưa có" : context.recentDishes.joined(separator: ", ")

        let systemPrompt = """
        Bạn là NutriCoach AI — trợ lý dinh dưỡng tiếng Việt thông minh, thân thiện và thực tế trong ứng dụng NutriLens.
        Hồ sơ dinh dưỡng hôm nay của người dùng:
        - Năng lượng: \(Int(context.consumedCalories))/\(Int(context.targetCalories)) kcal (còn \(remCal) kcal)
        - Đạm (Protein): \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g (còn \(remPro)g)
        - Tinh bột (Carb): \(Int(context.consumedCarbGrams))/\(Int(context.targetCarbGrams))g
        - Chất béo (Fat): \(Int(context.consumedFatGrams))/\(Int(context.targetFatGrams))g
        - Nước uống: \(context.waterMl)/\(context.waterGoalMl) ml
        - Các món đã ăn hôm nay: \(recentText)
        Hãy trả lời TRỰC TIẾP đúng câu hỏi của người dùng bằng tiếng Việt tự nhiên, ngắn gọn (3-5 câu), có số liệu cụ thể và gợi ý món Việt phù hợp nếu cần. Không dùng markdown như ** hay ###.
        """

        var chatMessages: [[String: String]] = [
            ["role": "system", "content": systemPrompt]
        ]
        for turn in history.suffix(6) {
            chatMessages.append([
                "role": turn.isUser ? "user" : "assistant",
                "content": turn.text
            ])
        }
        chatMessages.append(["role": "user", "content": message])

        let candidateModels = ["openrouter/free", "nvidia/nemotron-3.5-lightning:free"]
        for modelId in candidateModels {
            let bodyDict: [String: Any] = [
                "model": modelId,
                "reasoning": ["enabled": false],
                "messages": chatMessages,
                "temperature": 0.65,
                "max_tokens": 550
            ]
            guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyDict) else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 18
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("https://nutrilens.app", forHTTPHeaderField: "HTTP-Referer")
            request.setValue("NutriLens iOS", forHTTPHeaderField: "X-Title")
            request.httpBody = bodyData

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let msg = choices.first?["message"] as? [String: Any],
                      let rawText = msg["content"] as? String else {
                    continue
                }
                let cleaned = rawText
                    .replacingOccurrences(of: "**", with: "")
                    .replacingOccurrences(of: "###", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { continue }
                let suggestions = Self.smartDishSuggestions(for: message.lowercased(), remCal: remCal, remPro: remPro)
                return CoachChatReply(
                    reply: cleaned,
                    suggestedDishes: suggestions,
                    remainingCalories: remCal,
                    remainingProteinGrams: remPro,
                    source: "openrouter_ai"
                )
            } catch {
                continue
            }
        }
        return nil
    }

    private func askGeminiDirect(
        message: String,
        context: CoachNutritionContext,
        history: [(isUser: Bool, text: String)]
    ) async -> CoachChatReply? {
        let apiKey = privateGeminiAPIKey
        guard !apiKey.isEmpty,
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)") else {
            return nil
        }

        let remCal = max(0, Int((context.targetCalories - context.consumedCalories).rounded()))
        let remPro = max(0, Int((context.targetProteinGrams - context.consumedProteinGrams).rounded()))
        let recentText = context.recentDishes.isEmpty ? "Chưa có" : context.recentDishes.joined(separator: ", ")

        let systemInstruction = """
        Bạn là NutriCoach AI — trợ lý dinh dưỡng tiếng Việt thông minh, thân thiện và thực tế trong ứng dụng NutriLens.
        Hồ sơ dinh dưỡng hôm nay của người dùng:
        - Năng lượng: \(Int(context.consumedCalories))/\(Int(context.targetCalories)) kcal (còn \(remCal) kcal)
        - Đạm (Protein): \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g (còn \(remPro)g)
        - Tinh bột (Carb): \(Int(context.consumedCarbGrams))/\(Int(context.targetCarbGrams))g
        - Chất béo (Fat): \(Int(context.consumedFatGrams))/\(Int(context.targetFatGrams))g
        - Nước uống: \(context.waterMl)/\(context.waterGoalMl) ml
        - Các món đã ăn hôm nay: \(recentText)
        Hãy trả lời TRỰC TIẾP đúng câu hỏi của người dùng bằng tiếng Việt tự nhiên, ngắn gọn (3-5 câu), có số liệu cụ thể và gợi ý món Việt phù hợp nếu cần. Không dùng markdown phức tạp (không dùng ** hay ###).
        """

        var contents: [[String: Any]] = []
        for turn in history.suffix(6) {
            contents.append([
                "role": turn.isUser ? "user" : "model",
                "parts": [["text": turn.text]]
            ])
        }
        contents.append([
            "role": "user",
            "parts": [["text": message]]
        ])

        let bodyDict: [String: Any] = [
            "system_instruction": ["parts": [["text": systemInstruction]]],
            "contents": contents,
            "generationConfig": [
                "temperature": 0.65,
                "maxOutputTokens": 450
            ]
        ]

        guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyDict) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = bodyData

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let candidates = json["candidates"] as? [[String: Any]],
                  let content = candidates.first?["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]],
                  let text = parts.first?["text"] as? String else {
                return nil
            }
            let cleaned = text.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }
            let suggestions = Self.smartDishSuggestions(for: message.lowercased(), remCal: remCal, remPro: remPro)
            return CoachChatReply(
                reply: cleaned,
                suggestedDishes: suggestions,
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "gemini_live"
            )
        } catch {
            return nil
        }
    }

    public static func offlineCoachReply(context: CoachNutritionContext) -> CoachChatReply {
        offlineCoachReply(message: "", context: context)
    }

    public static func offlineCoachReply(message: String, context: CoachNutritionContext) -> CoachChatReply {
        let q = message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let remCal = max(0, Int((context.targetCalories - context.consumedCalories).rounded()))
        let overCal = max(0, Int((context.consumedCalories - context.targetCalories).rounded()))
        let remPro = max(0, Int((context.targetProteinGrams - context.consumedProteinGrams).rounded()))
        let remCarb = max(0, Int((context.targetCarbGrams - context.consumedCarbGrams).rounded()))
        let remFat = max(0, Int((context.targetFatGrams - context.consumedFatGrams).rounded()))
        let remWater = max(0, context.waterGoalMl - context.waterMl)

        // 0. Welcome message when empty
        if q.isEmpty {
            var lines: [String] = [
                "Chào bạn! Hôm nay bạn đã nạp \(Int(context.consumedCalories))/\(Int(context.targetCalories)) kcal và \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g đạm."
            ]
            if overCal > 0 {
                lines.append("Bạn đang vượt mục tiêu \(overCal) kcal — ưu tiên rau xanh, món luộc và uống thêm nước nhé.")
            } else if remPro >= 25 {
                lines.append("Bạn còn dư \(remCal) kcal nhưng đang thiếu khoảng \(remPro)g đạm. Hỏi tôi bất kỳ món ăn hoặc gợi ý bữa kế tiếp nào nhé!")
            } else {
                lines.append("Tỷ lệ dinh dưỡng hôm nay rất cân bằng (còn \(remCal) kcal). Bạn muốn tôi gợi ý bữa ăn hay tra cứu calo món nào?")
            }
            return CoachChatReply(
                reply: lines.joined(separator: " "),
                suggestedDishes: smartDishSuggestions(for: "", remCal: remCal, remPro: remPro),
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 1. Check if user is asking about a specific calorie cap (e.g. "dưới 500 kcal", "< 400 calo")
        if let cap = extractCalorieCap(from: q) {
            let matching = VietnameseNutritionDatabase.dishes
                .filter { Int($0.caloriesPerServing) <= cap }
                .sorted { $0.proteinPerServing > $1.proteinPerServing }
            let top = Array(matching.prefix(3))
            let suggestions = top.map { "\($0.vietnameseName) (\(Int($0.caloriesPerServing)) kcal · \(Int($0.proteinPerServing))g đạm)" }
            let reply: String
            if top.isEmpty {
                reply = "Trong danh mục món Việt tiêu chuẩn chưa có món chính nào dưới \(cap) kcal. Bạn có thể chọn 1/2 phần Gỏi Cuốn Tôm Thịt (~120 kcal) hoặc rau luộc kèm trứng luộc."
            } else {
                let mealLabel = q.contains("tối") ? "bữa tối" : (q.contains("sáng") ? "bữa sáng" : (q.contains("trưa") ? "bữa trưa" : "bữa ăn"))
                let budgetNote = cap <= remCal
                    ? "Mức \(cap) kcal rất vừa vặn với ngân sách còn lại hôm nay (\(remCal) kcal)."
                    : "Lưu ý bạn chỉ còn \(remCal) kcal cho hôm nay, nên chọn món nhỏ hơn ngưỡng \(remCal) kcal nếu muốn giữ đúng mục tiêu."
                reply = "Dưới đây là 3 gợi ý \(mealLabel) chuẩn Việt dưới \(cap) kcal giàu đạm nhất từ dữ liệu Viện Dinh Dưỡng Quốc Gia. \(budgetNote)"
            }
            return CoachChatReply(
                reply: reply,
                suggestedDishes: suggestions,
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 2. Check if user mentions a specific Vietnamese dish from the 30+ dish database
        if let dish = findMentionedDish(in: q) {
            let cal = Int(dish.caloriesPerServing)
            let fitsText = cal <= remCal
                ? "Món này hoàn toàn vừa với ngân sách còn lại hôm nay (\(remCal) kcal — ăn xong vẫn còn dư \(remCal - cal) kcal)."
                : "Nếu ăn đủ 1 phần (\(Int(dish.standardServingGrams))g) bạn sẽ vượt mục tiêu khoảng \(cal - remCal) kcal — gợi ý ăn 2/3 phần hoặc bớt tinh bột."
            let reply = "\(dish.vietnameseName) (\(Int(dish.standardServingGrams))g) cung cấp \(cal) kcal: Đạm \(Int(dish.proteinPerServing))g, Carb \(Int(dish.carbPerServing))g, Béo \(Int(dish.fatPerServing))g, Xơ \(Int(dish.fiberPerServing))g. \(fitsText)"
            let lighterAlternatives = VietnameseNutritionDatabase.dishes
                .filter { $0.id != dish.id && $0.caloriesPerServing <= max(Double(remCal), 350) }
                .prefix(2)
                .map { "\($0.vietnameseName) (\(Int($0.caloriesPerServing)) kcal)" }
            return CoachChatReply(
                reply: reply,
                suggestedDishes: ["\(dish.vietnameseName) (\(cal) kcal · \(Int(dish.proteinPerServing))g đạm)"] + lighterAlternatives,
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 3. Protein evaluation
        if q.contains("đạm") || q.contains("protein") {
            let pct = context.targetProteinGrams > 0 ? Int((context.consumedProteinGrams / context.targetProteinGrams) * 100) : 0
            let status: String
            if pct >= 95 {
                status = "Tuyệt vời! Bạn đã đạt \(pct)% mục tiêu đạm hôm nay (\(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g). Chỉ cần duy trì rau xanh và uống đủ nước."
            } else if pct >= 60 {
                status = "Bạn đã nạp \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g đạm (\(pct)%), còn thiếu khoảng \(remPro)g. Một khẩu phần thịt nạc, cá hoặc ức gà sẽ giúp bạn chạm mốc đẹp."
            } else {
                status = "Lượng đạm hôm nay đang hơi thấp: mới đạt \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g (\(pct)%, thiếu \(remPro)g). Ưu tiên bổ sung đạm nạc ngay ở bữa tiếp theo để giữ cơ và no lâu."
            }
            let highProtein = VietnameseNutritionDatabase.dishes
                .sorted { $0.proteinPerServing > $1.proteinPerServing }
                .prefix(3)
                .map { "\($0.vietnameseName) (\(Int($0.proteinPerServing))g đạm · \(Int($0.caloriesPerServing)) kcal)" }
            return CoachChatReply(
                reply: status,
                suggestedDishes: highProtein,
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 4. Water / Hydration
        if q.contains("nước") || q.contains("uống") || q.contains("khát") {
            let glassesLeft = Int(ceil(Double(remWater) / 250.0))
            let reply = remWater <= 0
                ? "Xuất sắc! Bạn đã uống đủ \(context.waterMl)/\(context.waterGoalMl) ml nước hôm nay. Cơ thể đang được cấp nước tối ưu."
                : "Hôm nay bạn đã uống \(context.waterMl)/\(context.waterGoalMl) ml nước, còn thiếu \(remWater) ml (khoảng \(glassesLeft) ly 250ml). Hãy uống rải đều mỗi 1–2 giờ để hỗ trợ trao đổi chất."
            return CoachChatReply(
                reply: reply,
                suggestedDishes: [],
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 5. Missing nutrients / Today's full macro gap analysis
        if q.contains("thiếu") || q.contains("chất gì") || q.contains("tổng kết") || q.contains("đánh giá") {
            var gaps: [String] = []
            if remPro >= 15 { gaps.append("thiếu \(remPro)g Đạm") }
            if remCarb >= 30 { gaps.append("còn \(remCarb)g Carb") }
            if remFat >= 12 { gaps.append("còn \(remFat)g Béo") }
            if remWater >= 400 { gaps.append("thiếu \(remWater) ml nước") }

            let gapSummary = gaps.isEmpty
                ? "Các nhóm chất chính hôm nay đã khá đầy đủ!"
                : "Hiện tại bạn đang \(gaps.joined(separator: ", "))."
            let recentNote = context.recentDishes.isEmpty
                ? ""
                : " Các món đã ghi nhận hôm nay: \(context.recentDishes.prefix(3).joined(separator: ", "))."
            let calNote = overCal > 0
                ? "Tổng năng lượng đã vượt \(overCal) kcal so với mục tiêu \(Int(context.targetCalories)) kcal."
                : "Ngân sách năng lượng còn lại là \(remCal) kcal."
            return CoachChatReply(
                reply: "\(gapSummary) \(calNote)\(recentNote)",
                suggestedDishes: smartDishSuggestions(for: q, remCal: remCal, remPro: remPro),
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 6. Weight loss / Muscle gain / Diet goal
        if q.contains("giảm cân") || q.contains("eat clean") || q.contains("ít béo") || q.contains("giảm mỡ") {
            let reply = "Để giảm cân bền vững, hãy giữ tổng calo dưới \(max(1200, Int(context.targetCalories) - 200)) kcal và đảm bảo đủ \(Int(context.targetProteinGrams))g đạm mỗi ngày. Hôm nay bạn còn \(remCal) kcal — ưu tiên món hấp, cuốn hoặc nước trong ít dầu mỡ dưới đây."
            let leanDishes = VietnameseNutritionDatabase.dishes
                .filter { $0.caloriesPerServing <= 380 && $0.fatPerServing <= 12 }
                .prefix(3)
                .map { "\($0.vietnameseName) (\(Int($0.caloriesPerServing)) kcal · Béo \(Int($0.fatPerServing))g)" }
            return CoachChatReply(
                reply: reply,
                suggestedDishes: Array(leanDishes),
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        if q.contains("tăng cơ") || q.contains("tăng cân") || q.contains("tập gym") {
            let reply = "Với mục tiêu tăng cơ, bạn nên nạp đủ \(Int(context.targetProteinGrams))g đạm/ngày (hiện đã có \(Int(context.consumedProteinGrams))g, còn thiếu \(remPro)g) kết hợp tinh bột phức sau tập. Dưới đây là các món Việt giàu năng lượng & đạm nhất."
            let bulkDishes = VietnameseNutritionDatabase.dishes
                .sorted { ($0.proteinPerServing * 10 + $0.caloriesPerServing) > ($1.proteinPerServing * 10 + $1.caloriesPerServing) }
                .prefix(3)
                .map { "\($0.vietnameseName) (\(Int($0.caloriesPerServing)) kcal · \(Int($0.proteinPerServing))g đạm)" }
            return CoachChatReply(
                reply: reply,
                suggestedDishes: Array(bulkDishes),
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 7. Meal-time suggestions (sáng / trưa / tối / phụ / gợi ý)
        if q.contains("sáng") || q.contains("trưa") || q.contains("tối") || q.contains("gợi ý") || q.contains("ăn gì") || q.contains("thực đơn") {
            let targetCap = q.contains("tối") ? min(max(remCal, 250), 500) : max(remCal, 350)
            let mealName = q.contains("sáng") ? "bữa sáng" : (q.contains("trưa") ? "bữa trưa" : (q.contains("tối") ? "bữa tối" : "bữa kế tiếp"))
            let picked = VietnameseNutritionDatabase.dishes
                .filter { Int($0.caloriesPerServing) <= targetCap }
                .sorted { abs($0.proteinPerServing - Double(remPro)) < abs($1.proteinPerServing - Double(remPro)) }
                .prefix(3)
            let suggestions = picked.map { "\($0.vietnameseName) (\(Int($0.caloriesPerServing)) kcal · \(Int($0.proteinPerServing))g đạm)" }
            let reply = "Với \(remCal) kcal và \(remPro)g đạm còn lại hôm nay, tôi gợi ý thực đơn \(mealName) nhẹ bụng mà vẫn đủ chất bên dưới (bạn có thể bấm trực tiếp vào món để xem chi tiết)."
            return CoachChatReply(
                reply: reply,
                suggestedDishes: suggestions.isEmpty ? smartDishSuggestions(for: q, remCal: remCal, remPro: remPro) : Array(suggestions),
                remainingCalories: remCal,
                remainingProteinGrams: remPro,
                source: "on_device_coach"
            )
        }

        // 8. Natural-language meal parsing inside chat (e.g. "vừa ăn 1 tô phở")
        let parsed = parseMealTextOffline(message)
        if !parsed.isEmpty {
            let totalCal = Int(parsed.reduce(0) { $0 + $1.calories })
            let totalPro = Int(parsed.reduce(0) { $0 + $1.proteinGrams })
            let names = parsed.map { "\($0.dishName) (\(Int($0.calories)) kcal)" }.joined(separator: ", ")
            let reply = "Tôi đã phân tích bữa ăn bạn vừa nêu: \(names) — tổng cộng khoảng \(totalCal) kcal và \(totalPro)g đạm. Bạn có thể chuyển sang tab \"Nhập bằng chữ\" phía trên để lưu nhanh vào Nhật ký chỉ với 1 chạm!"
            return CoachChatReply(
                reply: reply,
                suggestedDishes: parsed.map { "\($0.dishName) (\(Int($0.calories)) kcal · \(Int($0.proteinGrams))g đạm)" },
                remainingCalories: max(0, remCal - totalCal),
                remainingProteinGrams: max(0, remPro - totalPro),
                source: "on_device_coach"
            )
        }

        // 9. Smart contextual fallback
        let reply = "Về câu hỏi \"\(message)\": hôm nay bạn đã nạp \(Int(context.consumedCalories))/\(Int(context.targetCalories)) kcal (còn \(remCal) kcal), Đạm \(Int(context.consumedProteinGrams))/\(Int(context.targetProteinGrams))g, Nước \(context.waterMl)/\(context.waterGoalMl) ml. Bạn có thể hỏi cụ thể tên món (vd: \"Phở bò bao nhiêu calo?\"), mức calo (\"Bữa tối dưới 450 kcal\"), hoặc mục tiêu (\"Tư vấn giảm cân\", \"Đánh giá đạm\") để tôi phân tích chi tiết hơn nhé!"
        return CoachChatReply(
            reply: reply,
            suggestedDishes: smartDishSuggestions(for: q, remCal: remCal, remPro: remPro),
            remainingCalories: remCal,
            remainingProteinGrams: remPro,
            source: "on_device_coach"
        )
    }

    private static func extractCalorieCap(from query: String) -> Int? {
        guard query.contains("kcal") || query.contains("calo") || query.contains("dưới") || query.contains("<") else {
            return nil
        }
        let pattern = #"(\d{2,4})"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: query, range: NSRange(query.startIndex..., in: query)),
              let range = Range(match.range(at: 1), in: query),
              let value = Int(query[range]),
              (100...2500).contains(value) else {
            return nil
        }
        return value
    }

    private static func findMentionedDish(in query: String) -> VietnameseDishProfile? {
        let normalizedQuery = query.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        // Prioritize longer keyword matches so "bún bò huế" beats "bò"
        var bestMatch: (dish: VietnameseDishProfile, score: Int)? = nil
        for dish in VietnameseNutritionDatabase.dishes {
            let vnNorm = dish.vietnameseName.folding(options: .diacriticInsensitive, locale: .current).lowercased()
            if normalizedQuery.contains(vnNorm) {
                return dish
            }
            for kw in dish.keywords where kw.count >= 3 {
                let kwNorm = kw.folding(options: .diacriticInsensitive, locale: .current).lowercased()
                if normalizedQuery.contains(kwNorm) {
                    if bestMatch == nil || kwNorm.count > bestMatch!.score {
                        bestMatch = (dish, kwNorm.count)
                    }
                }
            }
        }
        return bestMatch?.dish
    }

    private static func smartDishSuggestions(for query: String, remCal: Int, remPro: Int) -> [String] {
        if remCal <= 300 {
            return ["Gỏi Cuốn Tôm Thịt (240 kcal · 14g đạm)", "Bánh Bèo Chén (220 kcal · 8g đạm)"]
        }
        if remPro >= 25 {
            return ["Phở Bò Tái Nạm (480 kcal · 32g đạm)", "Bún Bò Huế (580 kcal · 36g đạm)", "Gỏi Cuốn Tôm Thịt (240 kcal · 14g đạm)"]
        }
        return ["Bánh Mì Thịt Nguội (420 kcal · 18g đạm)", "Gỏi Cuốn Tôm Thịt (240 kcal · 14g đạm)"]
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

    // MARK: - 6. AI 7-Day Budget Meal Plan & Smart Grocery Generator (OpenRouter Live, Fast Pipe Format)

    public func generateAIBudgetMealPlan(
        dailyBudgetVND: Int,
        goal: BudgetDietGoal,
        userNote: String,
        healthGuardProfile: HealthGuardProfile
    ) async -> (days: [BudgetDayPlan], groceries: [GroceryChecklistItem], isAIGenerated: Bool) {
        let apiKey = privateOpenRouterAPIKey
        guard !apiKey.isEmpty,
              let url = URL(string: "https://openrouter.ai/api/v1/chat/completions") else {
            let fallback = BudgetMealPlannerEngine.generateWeek(dailyBudgetVND: dailyBudgetVND, goal: goal)
            return (fallback.days, fallback.groceries, false)
        }

        let condText = healthGuardProfile.conditions.map(\.title).joined(separator: ", ")
        let allergenText = healthGuardProfile.allergens.map(\.title).joined(separator: ", ")
        let extraNote = userNote.trimmingCharacters(in: .whitespacesAndNewlines)

        let minDaily = Int(Double(dailyBudgetVND) * 0.85)
        let exB = (Int(Double(dailyBudgetVND) * 0.25) / 1000) * 1000
        let exL = (Int(Double(dailyBudgetVND) * 0.40) / 1000) * 1000
        let exD = max(15000, dailyBudgetVND - exB - exL)
        let budgetTierHint: String = {
            if dailyBudgetVND >= 180_000 {
                return "Mức ngân sách CAO CẤP (\(dailyBudgetVND)đ/ngày): ưu tiên nguyên liệu chất lượng cao như cá hồi áp chảo, bò thăn/bít tết, tôm sú, hải sản tươi, bơ, hạt dinh dưỡng, sữa chua Hy Lạp, trái cây tươi. TUYỆT ĐỐI KHÔNG ra thực đơn rẻ tiền 100k."
            } else if dailyBudgetVND >= 120_000 {
                return "Mức ngân sách KHÁ (\(dailyBudgetVND)đ/ngày): kết hợp thịt bò, cá thu/diêu hồng, tôm, ức gà, rau xanh đa dạng và trái cây tráng miệng."
            } else {
                return "Mức ngân sách TIẾT KIỆM (\(dailyBudgetVND)đ/ngày): ưu tiên trứng, đậu hũ, ức gà, thịt heo nạc, rau theo mùa ngon bổ rẻ."
            }
        }()

        let prompt = """
        Thiết kế thực đơn 7 ngày món Việt (Thứ 2 đến Chủ Nhật, mỗi ngày 3 bữa Sáng/Trưa/Tối) + 10 mục đi chợ.
        - NGÂN SÁCH BẮT BUỘC MỖI NGÀY: tổng tiền 3 bữa Sáng + Trưa + Tối PHẢI NẰM TRONG KHOẢNG \(minDaily) VNĐ đến \(dailyBudgetVND) VNĐ.
        - \(budgetTierHint)
        - Mục tiêu: \(goal.title) (~\(goal.targetCalories) kcal/ngày).
        - Bệnh lý/chế độ: \(condText.isEmpty ? "Không" : condText).
        - Dị ứng cần tránh: \(allergenText.isEmpty ? "Không" : allergenText).
        - Ghi chú riêng: \(extraNote.isEmpty ? "Món Việt ngon, đa dạng 7 ngày không trùng lặp" : extraNote).

        CHỈ TRẢ VỀ CÁC DÒNG NGẮN THEO ĐÚNG ĐỊNH DẠNG (không giải thích, không markdown):
        D|Thứ 2|Sáng|Tên món|\(exB)|420|22|48|12
        D|Thứ 2|Trưa|Tên món|\(exL)|560|38|58|15
        D|Thứ 2|Tối|Tên món|\(exD)|410|32|34|12
        (Đủ 21 dòng D cho 7 ngày Thứ 2 -> Chủ Nhật, giá mỗi bữa phải tương xứng với ngân sách \(dailyBudgetVND) VNĐ/ngày)
        G|protein|Tên nguyên liệu đạm|800g
        G|vegetables|Tên rau củ|3 bó
        G|carbs|Tên tinh bột|1kg
        G|pantry|Tên gia vị|1 chai
        (10 dòng G với loại: protein, vegetables, carbs, pantry)
        """

        let candidateModels = ["nvidia/nemotron-3.5-lightning:free", "openrouter/free"]
        for modelId in candidateModels {
            let bodyDict: [String: Any] = [
                "model": modelId,
                "reasoning": ["enabled": false],
                "messages": [
                    ["role": "user", "content": prompt]
                ],
                "temperature": 0.55,
                "max_tokens": 1350
            ]
            guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyDict) else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 22
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("https://nutrilens.app", forHTTPHeaderField: "HTTP-Referer")
            request.setValue("NutriLens iOS", forHTTPHeaderField: "X-Title")
            request.httpBody = bodyData

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let msg = choices.first?["message"] as? [String: Any],
                      let rawText = msg["content"] as? String else {
                    continue
                }

                var mealsByDay: [String: [BudgetDishOption]] = [:]
                var dayOrder: [String] = []
                var groceries: [GroceryChecklistItem] = []

                for rawLine in rawText.components(separatedBy: .newlines) {
                    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    if line.hasPrefix("D|") {
                        let cols = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        guard cols.count >= 9 else { continue }
                        let dayLabel = cols[1]
                        let slot = cols[2]
                        let name = cols[3]
                        guard !dayLabel.isEmpty, !name.isEmpty else { continue }
                        let vnd = Int(cols[4].filter(\.isNumber)) ?? 30000
                        let cal = Int(cols[5].filter(\.isNumber)) ?? 420
                        let pro = Int(cols[6].filter(\.isNumber)) ?? 24
                        let carb = Int(cols[7].filter(\.isNumber)) ?? 48
                        let fat = Int(cols[8].filter(\.isNumber)) ?? 12

                        if mealsByDay[dayLabel] == nil {
                            dayOrder.append(dayLabel)
                            mealsByDay[dayLabel] = []
                        }
                        mealsByDay[dayLabel]?.append(
                            BudgetDishOption(
                                name: name,
                                mealSlot: slot,
                                estimatedVND: max(5000, vnd),
                                calories: max(50, cal),
                                proteinGrams: max(0, pro),
                                carbGrams: max(0, carb),
                                fatGrams: max(0, fat),
                                ingredients: []
                            )
                        )
                    } else if line.hasPrefix("G|") {
                        let cols = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        guard cols.count >= 4, !cols[2].isEmpty else { continue }
                        let cat: GroceryCategory = {
                            switch cols[1].lowercased() {
                            case "protein": return .protein
                            case "vegetables", "veg": return .vegetables
                            case "carbs", "carb": return .carbs
                            default: return .pantry
                            }
                        }()
                        groceries.append(
                            GroceryChecklistItem(
                                id: "\(cols[2])_\(cols[3])_\(groceries.count)",
                                name: cols[2],
                                countSummary: cols[3],
                                category: cat,
                                isChecked: false
                            )
                        )
                    }
                }

                guard dayOrder.count >= 3 else { continue }

                var builtDays: [BudgetDayPlan] = dayOrder.enumerated().compactMap { idx, key in
                    guard let meals = mealsByDay[key], !meals.isEmpty else { return nil }
                    return BudgetDayPlan(id: idx + 1, dayLabel: key, meals: meals)
                }

                // Pad any remaining days to 7 if model returned 5-6 days
                if builtDays.count < 7 {
                    let fallback = BudgetMealPlannerEngine.generateWeek(dailyBudgetVND: dailyBudgetVND, goal: goal)
                    for day in fallback.days where builtDays.count < 7 {
                        if !builtDays.contains(where: { $0.dayLabel == day.dayLabel }) {
                            builtDays.append(BudgetDayPlan(id: builtDays.count + 1, dayLabel: day.dayLabel, meals: day.meals))
                        }
                    }
                }

                if groceries.isEmpty {
                    groceries = BudgetMealPlannerEngine.generateWeek(dailyBudgetVND: dailyBudgetVND, goal: goal).groceries
                }

                return (builtDays, groceries, true)
            } catch {
                continue
            }
        }

        let fallback = BudgetMealPlannerEngine.generateWeek(dailyBudgetVND: dailyBudgetVND, goal: goal)
        return (fallback.days, fallback.groceries, false)
    }

    // MARK: - 7. AI Side-by-Side Dish Comparison (Any Free-Text Vietnamese/Global Dishes)

    public struct AIComparedDish: Equatable, Sendable {
        public let name: String
        public let servingGrams: Double
        public let calories: Double
        public let proteinGrams: Double
        public let carbGrams: Double
        public let fatGrams: Double
        public let fiberGrams: Double
        public let score: Int
    }

    public struct AIFoodComparisonResult: Equatable, Sendable {
        public let left: AIComparedDish
        public let right: AIComparedDish
        public let winnerIsLeft: Bool
        public let analysis: String
        public let tip: String
        public let isAIGenerated: Bool
    }

    public func compareDishesWithAI(
        dishA: String,
        dishB: String,
        remainingCalories: Double,
        healthGuardProfile: HealthGuardProfile
    ) async -> AIFoodComparisonResult {
        let cleanA = dishA.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanB = dishB.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = privateOpenRouterAPIKey

        if !apiKey.isEmpty,
           let url = URL(string: "https://openrouter.ai/api/v1/chat/completions") {
            let condText = healthGuardProfile.conditions.map(\.title).joined(separator: ", ")
            let allergenText = healthGuardProfile.allergens.map(\.title).joined(separator: ", ")

            let prompt = """
            So sánh dinh dưỡng 2 món ăn:
            - Món A: \(cleanA)
            - Món B: \(cleanB)
            Ngân sách calo còn lại hôm nay: \(Int(max(0, remainingCalories))) kcal.
            Hồ sơ sức khỏe: \(condText.isEmpty ? "Bình thường" : condText). Dị ứng: \(allergenText.isEmpty ? "Không" : allergenText).

            CHỈ TRẢ VỀ ĐÚNG 5 DÒNG THEO MẪU (không giải thích thêm, không markdown):
            A|Tên chuẩn Món A|gram|kcal|protein|carb|fat|fiber|điểm_0_đến_100
            B|Tên chuẩn Món B|gram|kcal|protein|carb|fat|fiber|điểm_0_đến_100
            WIN|A hoặc B
            ANALYSIS|2-3 câu ngắn phân tích vì sao nên chọn món thắng theo calo, đạm và hồ sơ sức khỏe.
            TIP|1 câu mẹo ăn món này lành mạnh hơn.
            """

            let candidateModels = ["nvidia/nemotron-3.5-lightning:free", "openrouter/free"]
            for modelId in candidateModels {
                let bodyDict: [String: Any] = [
                    "model": modelId,
                    "reasoning": ["enabled": false],
                    "messages": [["role": "user", "content": prompt]],
                    "temperature": 0.45,
                    "max_tokens": 450
                ]
                guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyDict) else { continue }

                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.timeoutInterval = 18
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                request.setValue("https://nutrilens.app", forHTTPHeaderField: "HTTP-Referer")
                request.setValue("NutriLens iOS", forHTTPHeaderField: "X-Title")
                request.httpBody = bodyData

                do {
                    let (data, response) = try await session.data(for: request)
                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                          let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let choices = json["choices"] as? [[String: Any]],
                          let msg = choices.first?["message"] as? [String: Any],
                          let rawText = msg["content"] as? String else {
                        continue
                    }

                    var leftDish: AIComparedDish?
                    var rightDish: AIComparedDish?
                    var winnerIsLeft = true
                    var analysis = ""
                    var tip = ""

                    func parseDishLine(_ cols: [String], fallbackName: String) -> AIComparedDish? {
                        guard cols.count >= 9 else { return nil }
                        func num(_ s: String, def: Double) -> Double {
                            let cleaned = s.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." }
                            return Double(cleaned) ?? def
                        }
                        return AIComparedDish(
                            name: cols[1].isEmpty ? fallbackName : cols[1],
                            servingGrams: max(50, num(cols[2], def: 300)),
                            calories: max(0, num(cols[3], def: 350)),
                            proteinGrams: max(0, num(cols[4], def: 15)),
                            carbGrams: max(0, num(cols[5], def: 45)),
                            fatGrams: max(0, num(cols[6], def: 10)),
                            fiberGrams: max(0, num(cols[7], def: 2)),
                            score: min(100, max(10, Int(num(cols[8], def: 75))))
                        )
                    }

                    for rawLine in rawText.components(separatedBy: .newlines) {
                        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                        let cols = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        if line.hasPrefix("A|") {
                            leftDish = parseDishLine(cols, fallbackName: cleanA)
                        } else if line.hasPrefix("B|") {
                            rightDish = parseDishLine(cols, fallbackName: cleanB)
                        } else if line.hasPrefix("WIN|"), cols.count >= 2 {
                            winnerIsLeft = !cols[1].uppercased().contains("B")
                        } else if line.hasPrefix("ANALYSIS|"), cols.count >= 2 {
                            analysis = cols.dropFirst().joined(separator: " ").replacingOccurrences(of: "**", with: "")
                        } else if line.hasPrefix("TIP|"), cols.count >= 2 {
                            tip = cols.dropFirst().joined(separator: " ").replacingOccurrences(of: "**", with: "")
                        }
                    }

                    if let l = leftDish, let r = rightDish {
                        return AIFoodComparisonResult(
                            left: l,
                            right: r,
                            winnerIsLeft: winnerIsLeft,
                            analysis: analysis.isEmpty ? "\(winnerIsLeft ? l.name : r.name) có tỷ lệ dinh dưỡng và năng lượng phù hợp hơn với mục tiêu hôm nay của bạn." : analysis,
                            tip: tip.isEmpty ? "Kết hợp thêm rau xanh và uống đủ nước lọc để tối ưu hấp thu." : tip,
                            isAIGenerated: true
                        )
                    }
                } catch {
                    continue
                }
            }
        }

        // Offline fallback using local VietnameseNutritionDatabase
        let fallbackA = Self.findMentionedDish(in: cleanA.lowercased()) ?? VietnameseNutritionDatabase.dishes[0]
        let fallbackB = Self.findMentionedDish(in: cleanB.lowercased()) ?? VietnameseNutritionDatabase.dishes[1]
        let evalA = HealthGuardEngine.evaluate(
            dishName: cleanA.isEmpty ? fallbackA.vietnameseName : cleanA,
            calories: fallbackA.caloriesPerServing, proteinGrams: fallbackA.proteinPerServing,
            carbGrams: fallbackA.carbPerServing, fatGrams: fallbackA.fatPerServing,
            fiberGrams: fallbackA.fiberPerServing, remainingCalories: remainingCalories, profile: healthGuardProfile
        )
        let evalB = HealthGuardEngine.evaluate(
            dishName: cleanB.isEmpty ? fallbackB.vietnameseName : cleanB,
            calories: fallbackB.caloriesPerServing, proteinGrams: fallbackB.proteinPerServing,
            carbGrams: fallbackB.carbPerServing, fatGrams: fallbackB.fatPerServing,
            fiberGrams: fallbackB.fiberPerServing, remainingCalories: remainingCalories, profile: healthGuardProfile
        )
        let l = AIComparedDish(name: cleanA.isEmpty ? fallbackA.vietnameseName : cleanA, servingGrams: fallbackA.standardServingGrams, calories: fallbackA.caloriesPerServing, proteinGrams: fallbackA.proteinPerServing, carbGrams: fallbackA.carbPerServing, fatGrams: fallbackA.fatPerServing, fiberGrams: fallbackA.fiberPerServing, score: evalA.score)
        let r = AIComparedDish(name: cleanB.isEmpty ? fallbackB.vietnameseName : cleanB, servingGrams: fallbackB.standardServingGrams, calories: fallbackB.caloriesPerServing, proteinGrams: fallbackB.proteinPerServing, carbGrams: fallbackB.carbPerServing, fatGrams: fallbackB.fatPerServing, fiberGrams: fallbackB.fiberPerServing, score: evalB.score)
        let winLeft = l.score >= r.score
        let winDish = winLeft ? l : r
        return AIFoodComparisonResult(
            left: l, right: r, winnerIsLeft: winLeft,
            analysis: "\(winDish.name) đạt \(winDish.score)/100 điểm Health Guard với \(Int(winDish.calories)) kcal và \(Int(winDish.proteinGrams))g đạm — phù hợp hơn với ngân sách còn \(Int(max(0, remainingCalories))) kcal.",
            tip: (winLeft ? evalA.tips.first : evalB.tips.first) ?? "Bổ sung thêm rau xanh và nước lọc để cân bằng bữa ăn.",
            isAIGenerated: false
        )
    }

    // MARK: - 8. AI Vision Fridge-to-Table Ingredient Analyzer & Recipe Generator

    public struct AIFridgeAnalysisResult: Sendable {
        public let detectedIngredients: [String]
        public let recipes: [FridgeRecipe]
        public let isAIGenerated: Bool
    }

    public func analyzeFridgePhotoWithAI(
        jpegData: Data,
        remainingCalories: Double,
        healthGuardProfile: HealthGuardProfile
    ) async -> AIFridgeAnalysisResult {
        let apiKey = privateOpenRouterAPIKey
        guard !apiKey.isEmpty,
              let url = URL(string: "https://openrouter.ai/api/v1/chat/completions") else {
            return AIFridgeAnalysisResult(detectedIngredients: [], recipes: [], isAIGenerated: false)
        }

        let condText = healthGuardProfile.conditions.map(\.title).joined(separator: ", ")
        let allergenText = healthGuardProfile.allergens.map(\.title).joined(separator: ", ")
        let base64Image = jpegData.base64EncodedString()

        let prompt = """
        Nhìn ảnh nguyên liệu/tủ lạnh này và:
        1. Liệt kê các nguyên liệu thực phẩm thấy được trong ảnh bằng tiếng Việt.
        2. Đề xuất 3 món Việt ngon nấu được ngay từ các nguyên liệu đó, phù hợp ngân sách còn \(Int(max(250, remainingCalories))) kcal.
        - Hồ sơ sức khỏe: \(condText.isEmpty ? "Bình thường" : condText). Dị ứng cần tránh: \(allergenText.isEmpty ? "Không" : allergenText).

        CHỈ TRẢ VỀ ĐÚNG 4 DÒNG THEO MẪU (không giải thích, không markdown):
        INGREDIENTS|Nguyên liệu 1, Nguyên liệu 2, Nguyên liệu 3
        R|Tên món Việt 1|số_phút|kcal|protein|carb|fat|Bước 1; Bước 2; Bước 3
        R|Tên món Việt 2|số_phút|kcal|protein|carb|fat|Bước 1; Bước 2; Bước 3
        R|Tên món Việt 3|số_phút|kcal|protein|carb|fat|Bước 1; Bước 2; Bước 3
        """

        let candidateModels = ["nvidia/nemotron-3.5-super-vl:free", "openrouter/free"]
        for modelId in candidateModels {
            let bodyDict: [String: Any] = [
                "model": modelId,
                "reasoning": ["enabled": false],
                "messages": [
                    [
                        "role": "user",
                        "content": [
                            ["type": "text", "text": prompt],
                            ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64Image)"]]
                        ]
                    ]
                ],
                "temperature": 0.5,
                "max_tokens": 700
            ]
            guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyDict) else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 22
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("https://nutrilens.app", forHTTPHeaderField: "HTTP-Referer")
            request.setValue("NutriLens iOS", forHTTPHeaderField: "X-Title")
            request.httpBody = bodyData

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let msg = choices.first?["message"] as? [String: Any],
                      let rawText = msg["content"] as? String else {
                    continue
                }

                var detected: [String] = []
                var recipes: [FridgeRecipe] = []

                func num(_ s: String, def: Double) -> Double {
                    let cleaned = s.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." }
                    return Double(cleaned) ?? def
                }

                for rawLine in rawText.components(separatedBy: .newlines) {
                    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    let cols = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if line.hasPrefix("INGREDIENTS|"), cols.count >= 2 {
                        detected = cols[1]
                            .components(separatedBy: ",")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                    } else if line.hasPrefix("R|"), cols.count >= 8, !cols[1].isEmpty {
                        let steps = cols[7]
                            .components(separatedBy: ";")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                        recipes.append(
                            FridgeRecipe(
                                id: "ai_fridge_\(recipes.count)_\(cols[1])",
                                title: cols[1].replacingOccurrences(of: "**", with: ""),
                                requiredIngredients: detected,
                                cookMinutes: max(5, Int(num(cols[2], def: 15))),
                                calories: max(50, num(cols[3], def: 350)),
                                proteinGrams: max(0, num(cols[4], def: 24)),
                                carbGrams: max(0, num(cols[5], def: 30)),
                                fatGrams: max(0, num(cols[6], def: 12)),
                                steps: steps.isEmpty ? ["Sơ chế nguyên liệu vừa nhận diện và chế biến ít dầu mỡ."] : steps
                            )
                        )
                    }
                }

                if !recipes.isEmpty {
                    return AIFridgeAnalysisResult(
                        detectedIngredients: detected,
                        recipes: recipes,
                        isAIGenerated: true
                    )
                }
            } catch {
                continue
            }
        }

        return AIFridgeAnalysisResult(detectedIngredients: [], recipes: [], isAIGenerated: false)
    }
}
