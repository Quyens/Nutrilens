//
//  NutriLensWidget.swift
//  NutriLensWidget
//
//  Home Screen Widget displaying daily calories, macro breakdown,
//  hydration progress, and a quick-scan deep link into NutriLens.
//

import WidgetKit
import SwiftUI
import AppIntents

struct AddWaterWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Thêm 250ml nước"
    static var description = IntentDescription("Ghi nhanh 250ml nước uống ngay trên màn hình chính.")

    func perform() async throws -> some IntentResult {
        WidgetSnapshotService.incrementWater(byMl: 250)
        return .result()
    }
}

struct NutriLensWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: DailyNutritionWidgetSnapshot
}

struct NutriLensTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> NutriLensWidgetEntry {
        NutriLensWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (NutriLensWidgetEntry) -> Void) {
        let snapshot = WidgetSnapshotService.load() ?? .placeholder
        completion(NutriLensWidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NutriLensWidgetEntry>) -> Void) {
        let snapshot = WidgetSnapshotService.load() ?? .placeholder
        let entry = NutriLensWidgetEntry(date: Date(), snapshot: snapshot)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct NutriLensWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NutriLensWidgetEntry

    private let brandGreen = Color(red: 0.17, green: 0.48, blue: 0.31)
    private let mintAccent = Color(red: 0.32, green: 0.68, blue: 0.47)
    private let waterBlue = Color(red: 0.16, green: 0.54, blue: 0.85)

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumView
            default:
                smallView
            }
        }
        .widgetURL(URL(string: "nutrilens://scan"))
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.98, blue: 0.96),
                    Color(red: 0.91, green: 0.96, blue: 0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("NutriLens", systemImage: "leaf.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(brandGreen)
                Spacer()
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(brandGreen)
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(brandGreen.opacity(0.18), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: entry.snapshot.calorieProgress)
                        .stroke(brandGreen, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(entry.snapshot.calorieProgress * 100))%")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(brandGreen)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.snapshot.consumedCalories)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("/ \(entry.snapshot.calorieGoal) kcal")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 10))
                    .foregroundColor(waterBlue)
                Text("\(entry.snapshot.waterMl)/\(entry.snapshot.waterGoalMl) ml")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Hôm nay", systemImage: "leaf.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(brandGreen)
                    if entry.snapshot.streakDays > 0 {
                        Text("🔥\(entry.snapshot.streakDays)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.orange)
                    }
                }

                ZStack {
                    Circle()
                        .stroke(brandGreen.opacity(0.18), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: entry.snapshot.calorieProgress)
                        .stroke(
                            LinearGradient(colors: [brandGreen, mintAccent], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(entry.snapshot.consumedCalories)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        Text("kcal")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 72, height: 72)

                Text("Còn \(entry.snapshot.remainingCalories) kcal")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(brandGreen)
            }

            VStack(alignment: .leading, spacing: 7) {
                macroRow(label: "Đạm", value: "\(entry.snapshot.proteinGrams)g", color: .blue)
                macroRow(label: "Carb", value: "\(entry.snapshot.carbGrams)g", color: .orange)
                macroRow(label: "Béo", value: "\(entry.snapshot.fatGrams)g", color: .pink)

                Divider()

                HStack(spacing: 6) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 11))
                        .foregroundColor(waterBlue)
                    Text("\(entry.snapshot.waterMl)ml")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(intent: AddWaterWidgetIntent()) {
                        Text("+250ml")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(waterBlue)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func macroRow(label: String, value: String, color: Color) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
        }
    }
}

struct NutriLensDailyWidget: Widget {
    let kind: String = "NutriLensDailyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NutriLensTimelineProvider()) { entry in
            NutriLensWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("NutriLens Hôm Nay")
        .description("Theo dõi nhanh Calo, Đạm/Carb/Béo, nước uống và mở camera quét món.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct NutriLensWidgetBundle: WidgetBundle {
    var body: some Widget {
        NutriLensDailyWidget()
    }
}
