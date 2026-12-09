//
//  NutriCoachView.swift
//  NutriLens
//
//  Trụ cột 2 & 4 (V2.0): AI Nutrition Coach Chat + Natural-Language Vietnamese Meal Parser
//  Connects to FastAPI backend (/api/v1/coach/chat & /api/v1/ai/parse-meal) with seamless offline fallback.
//

import SwiftUI

public struct NutriCoachMessage: Identifiable, Equatable {
    public let id = UUID()
    public let isUser: Bool
    public let text: String
    public let suggestions: [String]
}

public struct NutriCoachView: View {
    @Environment(\.dismiss) private var dismiss
    public let context: CoachNutritionContext
    public var onQuickLogParsedItems: (([CloudNutritionEstimate]) -> Void)?

    @State private var messages: [NutriCoachMessage] = []
    @State private var inputText: String = ""
    @State private var isLoading: Bool = false
    @State private var mealTextInput: String = ""
    @State private var parsedItems: [CloudNutritionEstimate] = []
    @State private var selectedTab: Int = 0

    private let quickPrompts = [
        "Hôm nay tôi còn thiếu chất gì?",
        "Gợi ý bữa tối dưới 500 kcal",
        "Đánh giá lượng đạm hôm nay"
    ]

    public init(
        context: CoachNutritionContext,
        onQuickLogParsedItems: (([CloudNutritionEstimate]) -> Void)? = nil
    ) {
        self.context = context
        self.onQuickLogParsedItems = onQuickLogParsedItems
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Chế độ", selection: $selectedTab) {
                    Text("Trợ lý AI Coach").tag(0)
                    Text("Nhập nhanh bằng chữ").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if selectedTab == 0 {
                    coachChatSection
                } else {
                    quickMealParserSection
                }
            }
            .background(AppColors.background.ignoresSafeArea())
            .navigationTitle("NutriCoach AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(AppColors.primary)
                }
            }
            .task {
                if messages.isEmpty {
                    let welcome = NutriLensAPIClient.offlineCoachReply(context: context)
                    messages = [NutriCoachMessage(isUser: false, text: welcome.reply, suggestions: welcome.suggestedDishes)]
                }
            }
        }
    }

    private var coachChatSection: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(messages) { msg in
                        VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 6) {
                            Text(msg.text)
                                .font(.system(size: 14))
                                .foregroundColor(msg.isUser ? .white : AppColors.textPrimary)
                                .padding(12)
                                .background(msg.isUser ? AppColors.primary : Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                            if !msg.suggestions.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Gợi ý món Việt phù hợp:")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(AppColors.textSecondary)
                                    ForEach(msg.suggestions, id: \.self) { dish in
                                        HStack(spacing: 6) {
                                            Image(systemName: "leaf.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(AppColors.primary)
                                            Text(dish)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(AppColors.textPrimary)
                                        }
                                    }
                                }
                                .padding(10)
                                .background(AppColors.primary.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: msg.isUser ? .trailing : .leading)
                    }
                    if isLoading {
                        ProgressView("NutriCoach đang phân tích...")
                            .font(.system(size: 12))
                            .padding(.top, 4)
                    }
                }
                .padding(16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickPrompts, id: \.self) { prompt in
                        Button {
                            sendMessage(prompt)
                        } label: {
                            Text(prompt)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(AppColors.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(AppColors.primary.opacity(0.1))
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }

            HStack(spacing: 10) {
                TextField("Hỏi NutriCoach về bữa ăn hôm nay...", text: $inputText)
                    .textFieldStyle(.roundedBorder)
                Button {
                    let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    inputText = ""
                    sendMessage(text)
                } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundColor(.white)
                        .padding(10)
                        .background(AppColors.primary)
                        .clipShape(Circle())
                }
                .disabled(isLoading)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private var quickMealParserSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Nhập bữa ăn bằng ngôn ngữ tự nhiên")
                    .font(AppTypography.headline)
                    .foregroundColor(AppColors.textPrimary)

                Text("Ví dụ: \"1 tô phở bò và 1 ly cà phê sữa đá\" hoặc \"2 ổ bánh mì, 1 ly trà sữa\"")
                    .font(.system(size: 12))
                    .foregroundColor(AppColors.textSecondary)

                TextEditor(text: $mealTextInput)
                    .frame(height: 92)
                    .padding(8)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                Button {
                    parseMeal()
                } label: {
                    HStack {
                        Image(systemName: "sparkles")
                        Text(isLoading ? "Đang tách món..." : "Phân tích Calo & Dinh dưỡng")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppColors.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isLoading || mealTextInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if !parsedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kết quả tách món (\(parsedItems.count) món)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        ForEach(parsedItems, id: \.canonicalSlug) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.dishName)
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("Đạm \(Int(item.proteinGrams))g · Carb \(Int(item.carbGrams))g · Béo \(Int(item.fatGrams))g")
                                        .font(.system(size: 12))
                                        .foregroundColor(AppColors.textSecondary)
                                }
                                Spacer()
                                Text("\(Int(item.calories)) kcal")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(AppColors.primary)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        if let onQuickLogParsedItems {
                            Button {
                                onQuickLogParsedItems(parsedItems)
                                dismiss()
                            } label: {
                                Text("Ghi nhận vào Nhật ký")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppColors.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func sendMessage(_ text: String) {
        messages.append(NutriCoachMessage(isUser: true, text: text, suggestions: []))
        isLoading = true
        Task {
            let reply = await NutriLensAPIClient.shared.askCoach(message: text, context: context)
            await MainActor.run {
                messages.append(NutriCoachMessage(isUser: false, text: reply.reply, suggestions: reply.suggestedDishes))
                isLoading = false
            }
        }
    }

    private func parseMeal() {
        let query = mealTextInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        isLoading = true
        Task {
            let items = await NutriLensAPIClient.shared.parseMealText(query)
            await MainActor.run {
                parsedItems = items
                isLoading = false
            }
        }
    }
}
