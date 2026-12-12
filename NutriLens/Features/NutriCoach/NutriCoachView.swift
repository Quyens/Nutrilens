//
//  NutriCoachView.swift
//  NutriLens
//
//  Fresh Botanical V2.0: AI Nutrition Coach Chat + Natural-Language Vietnamese Meal Parser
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

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.22, green: 0.72, blue: 0.44),
            Color(red: 0.10, green: 0.58, blue: 0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(
        context: CoachNutritionContext,
        onQuickLogParsedItems: (([CloudNutritionEstimate]) -> Void)? = nil
    ) {
        self.context = context
        self.onQuickLogParsedItems = onQuickLogParsedItems
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Custom Fresh Botanical Header
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(brandGradient)
                        .frame(width: 36, height: 36)
                    Image(systemName: "ellipsis.message.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("NutriCoach AI")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text("Trợ lý dinh dưỡng & tách món thông minh")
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
            .padding(.bottom, 12)

            // Botanical Pill Segmented Switcher
            HStack(spacing: 6) {
                tabPill(title: "Trợ lý AI", icon: "sparkles", index: 0)
                tabPill(title: "Nhập bằng chữ", icon: "text.bubble.fill", index: 1)
            }
            .padding(4)
            .background(Color.white.opacity(0.9))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
            .padding(.horizontal, 18)
            .padding(.bottom, 10)

            if selectedTab == 0 {
                coachChatSection
            } else {
                quickMealParserSection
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
        .task {
            if messages.isEmpty {
                let welcome = NutriLensAPIClient.offlineCoachReply(context: context)
                messages = [NutriCoachMessage(isUser: false, text: welcome.reply, suggestions: welcome.suggestedDishes)]
            }
        }
    }

    private func tabPill(title: String, icon: String, index: Int) -> some View {
        let active = selectedTab == index
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                selectedTab = index
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .bold))
            }
            .foregroundColor(active ? .white : AppColors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(
                Group {
                    if active {
                        brandGradient
                    } else {
                        Color.clear
                    }
                }
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var coachChatSection: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(messages) { msg in
                        VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 8) {
                            Text(msg.text)
                                .font(.system(size: 14))
                                .lineSpacing(2.5)
                                .foregroundColor(msg.isUser ? .white : AppColors.textPrimary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .background(
                                    Group {
                                        if msg.isUser {
                                            brandGradient
                                        } else {
                                            Color.white.opacity(0.96)
                                        }
                                    }
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(msg.isUser ? Color.clear : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1)
                                )
                                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)

                            if !msg.suggestions.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Gợi ý món Việt phù hợp")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(Color(red: 0.12, green: 0.45, blue: 0.28))
                                    ForEach(msg.suggestions, id: \.self) { dish in
                                        HStack(spacing: 7) {
                                            Image(systemName: "leaf.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(Color(red: 0.16, green: 0.62, blue: 0.36))
                                            Text(dish)
                                                .font(.system(size: 12.5, weight: .medium))
                                                .foregroundColor(AppColors.textPrimary)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(Color(red: 0.91, green: 0.97, blue: 0.93).opacity(0.95))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color(red: 0.82, green: 0.91, blue: 0.85), lineWidth: 1)
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: msg.isUser ? .trailing : .leading)
                    }

                    if isLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                                .tint(AppColors.primary)
                            Text("NutriCoach đang phân tích...")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.9))
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }

            // Quick Prompt Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickPrompts, id: \.self) { prompt in
                        Button {
                            sendMessage(prompt)
                        } label: {
                            Text(prompt)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color(red: 0.10, green: 0.48, blue: 0.29))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.95))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color(red: 0.82, green: 0.91, blue: 0.85), lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }

            // Clean Botanical Input Bar
            HStack(spacing: 10) {
                TextField("Hỏi NutriCoach về bữa ăn hôm nay...", text: $inputText)
                    .font(.system(size: 14))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Color.white)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                Button {
                    let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    inputText = ""
                    sendMessage(text)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 40, height: 40)
                        .background(brandGradient)
                        .clipShape(Circle())
                        .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.28), radius: 6, x: 0, y: 3)
                }
                .disabled(isLoading)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
    }

    private var quickMealParserSection: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nhập bữa ăn bằng tiếng Việt tự nhiên")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)

                    Text("Ví dụ: \"1 tô phở bò và 1 ly cà phê sữa đá\" hoặc \"2 ổ bánh mì, 1 ly trà sữa\"")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.textSecondary)

                    TextEditor(text: $mealTextInput)
                        .font(.system(size: 14))
                        .frame(height: 92)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1)
                        )

                    Button {
                        parseMeal()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                            Text(isLoading ? "Đang tách món..." : "Phân tích Calo & Dinh dưỡng")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(brandGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                    .disabled(isLoading || mealTextInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(16)
                .background(Color.white.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)

                if !parsedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kết quả tách món (\(parsedItems.count) món)")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        ForEach(parsedItems, id: \.canonicalSlug) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.dishName)
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundColor(AppColors.textPrimary)
                                    Text("Đạm \(Int(item.proteinGrams))g · Carb \(Int(item.carbGrams))g · Béo \(Int(item.fatGrams))g")
                                        .font(.system(size: 12))
                                        .foregroundColor(AppColors.textSecondary)
                                }
                                Spacer()
                                Text("\(Int(item.calories)) kcal")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Color(red: 0.10, green: 0.58, blue: 0.34))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color(red: 0.90, green: 0.96, blue: 0.92))
                                    .clipShape(Capsule())
                            }
                            .padding(14)
                            .background(Color.white.opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1)
                            )
                        }

                        if let onQuickLogParsedItems {
                            Button {
                                onQuickLogParsedItems(parsedItems)
                                dismiss()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("Ghi nhận vào Nhật ký")
                                }
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(brandGradient)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: Color(red: 0.10, green: 0.58, blue: 0.34).opacity(0.28), radius: 8, x: 0, y: 4)
                            }
                            .padding(.top, 4)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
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
