//
//  IntermittentFastingView.swift
//  NutriLens
//
//  V3.1: Real-Time Intermittent Fasting (14:10 / 16:8 / 18:6 / 20:4) Biological Stage Timer
//  with UserDefaults persistence & real iOS UNUserNotificationCenter completion alert.
//

import Foundation
import SwiftUI
import UserNotifications

public enum FastingProtocol: String, CaseIterable, Codable, Identifiable, Sendable {
    case p14_10 = "14:10"
    case p16_8 = "16:8"
    case p18_6 = "18:6"
    case p20_4 = "20:4"

    public var id: String { rawValue }

    public var fastingHours: Int {
        switch self {
        case .p14_10: return 14
        case .p16_8: return 16
        case .p18_6: return 18
        case .p20_4: return 20
        }
    }

    public var eatingHours: Int { 24 - fastingHours }

    public var subtitle: String {
        switch self {
        case .p14_10: return "Dễ bắt đầu"
        case .p16_8: return "Phổ biến nhất"
        case .p18_6: return "Đốt mỡ sâu"
        case .p20_4: return "Nâng cao"
        }
    }
}

public enum FastingBiologicalStage: Int, CaseIterable, Identifiable, Sendable {
    case digestion = 0      // 0 - 4h
    case bloodSugarDrop = 1 // 4 - 12h
    case fatBurning = 2     // 12 - 16h
    case autophagy = 3      // 16h+

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .digestion: return "Tiêu hóa & Hấp thu"
        case .bloodSugarDrop: return "Ổn định Đường huyết"
        case .fatBurning: return "Đốt Mỡ (Fat Burning)"
        case .autophagy: return "Tự Thực Tế Bào (Autophagy)"
        }
    }

    public var hourRangeLabel: String {
        switch self {
        case .digestion: return "0 – 4 giờ"
        case .bloodSugarDrop: return "4 – 12 giờ"
        case .fatBurning: return "12 – 16 giờ"
        case .autophagy: return "16+ giờ"
        }
    }

    public var description: String {
        switch self {
        case .digestion: return "Cơ thể đang tiêu hóa thức ăn, đường huyết và Insulin ở mức cao."
        case .bloodSugarDrop: return "Insulin hạ xuống thấp, cơ thể bắt đầu sử dụng Glycogen dự trữ."
        case .fatBurning: return "Cơ thể chuyển sang đốt cháy mô mỡ làm nguồn năng lượng chính."
        case .autophagy: return "Kích hoạt cơ chế dọn dẹp & tái tạo tế bào chuyên sâu."
        }
    }

    public var icon: String {
        switch self {
        case .digestion: return "fork.knife"
        case .bloodSugarDrop: return "waveform.path.ecg"
        case .fatBurning: return "flame.fill"
        case .autophagy: return "sparkles"
        }
    }

    public static func stage(forElapsedHours hours: Double) -> FastingBiologicalStage {
        if hours < 4 { return .digestion }
        if hours < 12 { return .bloodSugarDrop }
        if hours < 16 { return .fatBurning }
        return .autophagy
    }
}

@MainActor
public final class IntermittentFastingStore: ObservableObject {
    public static let shared = IntermittentFastingStore()

    private static let activeStartKey = "nutrilens.v3.fasting.start_date"
    private static let protocolKey = "nutrilens.v3.fasting.protocol"
    private static let completedCountKey = "nutrilens.v3.fasting.completed_count"
    private static let notificationId = "com.nutrilens.fasting.complete"

    @Published public var selectedProtocol: FastingProtocol {
        didSet {
            UserDefaults.standard.set(selectedProtocol.rawValue, forKey: Self.protocolKey)
        }
    }

    @Published public var activeStartDate: Date? {
        didSet {
            if let d = activeStartDate {
                UserDefaults.standard.set(d.timeIntervalSince1970, forKey: Self.activeStartKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.activeStartKey)
            }
        }
    }

    @Published public var completedFastsCount: Int {
        didSet {
            UserDefaults.standard.set(completedFastsCount, forKey: Self.completedCountKey)
        }
    }

    public var isFasting: Bool { activeStartDate != nil }

    public init() {
        let rawProto = UserDefaults.standard.string(forKey: Self.protocolKey) ?? FastingProtocol.p16_8.rawValue
        self.selectedProtocol = FastingProtocol(rawValue: rawProto) ?? .p16_8
        let ts = UserDefaults.standard.double(forKey: Self.activeStartKey)
        self.activeStartDate = ts > 0 ? Date(timeIntervalSince1970: ts) : nil
        self.completedFastsCount = UserDefaults.standard.integer(forKey: Self.completedCountKey)
    }

    public func startFast(at date: Date = Date()) {
        activeStartDate = date
        scheduleCompletionNotification(start: date, hours: selectedProtocol.fastingHours)
    }

    public func endFast(at date: Date = Date()) {
        if let start = activeStartDate {
            let elapsedHours = date.timeIntervalSince(start) / 3600.0
            if elapsedHours >= Double(selectedProtocol.fastingHours) * 0.85 {
                completedFastsCount += 1
                AppNotificationStore.shared.post(
                    category: .achievement,
                    title: "Hoàn thành chu kỳ nhịn ăn \(selectedProtocol.rawValue)!",
                    body: String(format: "Bạn đã duy trì %.1f giờ nhịn ăn. Hãy mở bữa nhẹ nhàng với đạm nạc và rau xanh.", elapsedHours),
                    sendSystemPush: false
                )
            }
        }
        activeStartDate = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationId])
    }

    public func elapsedSeconds(now: Date = Date()) -> TimeInterval {
        guard let start = activeStartDate else { return 0 }
        return max(0, now.timeIntervalSince(start))
    }

    public func progress(now: Date = Date()) -> Double {
        let total = Double(selectedProtocol.fastingHours * 3600)
        guard total > 0 else { return 0 }
        return min(1.0, elapsedSeconds(now: now) / total)
    }

    public func formattedCountdown(now: Date = Date()) -> String {
        let total = Double(selectedProtocol.fastingHours * 3600)
        let rem = max(0, Int(total - elapsedSeconds(now: now)))
        let h = rem / 3600
        let m = (rem % 3600) / 60
        let s = rem % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    public func formattedElapsed(now: Date = Date()) -> String {
        let elapsed = Int(elapsedSeconds(now: now))
        let h = elapsed / 3600
        let m = (elapsed % 3600) / 60
        let s = elapsed % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    private func scheduleCompletionNotification(start: Date, hours: Int) {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Hoàn thành nhịn ăn \(hours) giờ!"
            content.body = "Đã đến khung giờ mở bữa. Hãy ưu tiên món giàu đạm và chất xơ lành mạnh nhé!"
            content.sound = .default

            let interval = max(5, start.addingTimeInterval(TimeInterval(hours * 3600)).timeIntervalSinceNow)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(identifier: Self.notificationId, content: content, trigger: trigger)
            center.add(request)
        }
    }
}

public struct IntermittentFastingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = IntermittentFastingStore.shared

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(brandGradient).frame(width: 38, height: 38)
                    Image(systemName: "timer")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nhịn Ăn Gián Đoạn")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text("Đồng hồ sinh học · Đã hoàn thành \(store.completedFastsCount) chu kỳ")
                        .font(.system(size: 11.5))
                        .foregroundColor(AppColors.textSecondary)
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

            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                let now = context.date
                let progress = store.progress(now: now)
                let elapsedHours = store.elapsedSeconds(now: now) / 3600.0
                let currentStage = FastingBiologicalStage.stage(forElapsedHours: elapsedHours)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Protocol Selector
                        HStack(spacing: 8) {
                            ForEach(FastingProtocol.allCases) { proto in
                                let active = store.selectedProtocol == proto
                                Button {
                                    store.selectedProtocol = proto
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(proto.rawValue)
                                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                                        Text(proto.subtitle)
                                            .font(.system(size: 10))
                                            .opacity(0.85)
                                    }
                                    .foregroundColor(active ? .white : AppColors.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(active ? AnyView(brandGradient) : AnyView(Color.white.opacity(0.95)))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(active ? Color.clear : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .disabled(store.isFasting)
                            }
                        }

                        // Circular Biological Timer Card
                        VStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .stroke(Color(red: 0.88, green: 0.95, blue: 0.91), lineWidth: 16)
                                    .frame(width: 210, height: 210)

                                Circle()
                                    .trim(from: 0, to: CGFloat(progress))
                                    .stroke(brandGradient, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 210, height: 210)
                                    .animation(.easeOut(duration: 0.35), value: progress)

                                VStack(spacing: 5) {
                                    Text(store.isFasting ? "ĐÃ NHỊN ĐƯỢC" : "SẴN SÀNG NHỊN \(store.selectedProtocol.fastingHours)H")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color(red: 0.14, green: 0.56, blue: 0.34))

                                    Text(store.isFasting ? store.formattedElapsed(now: now) : "\(store.selectedProtocol.fastingHours):00:00")
                                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(AppColors.textPrimary)

                                    if store.isFasting {
                                        Text("Còn lại \(store.formattedCountdown(now: now))")
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundColor(AppColors.textSecondary)
                                    } else {
                                        Text("Khung ăn: \(store.selectedProtocol.eatingHours) giờ")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                }
                            }
                            .padding(.top, 6)

                            if store.isFasting {
                                HStack(spacing: 8) {
                                    Image(systemName: currentStage.icon)
                                        .foregroundColor(Color(red: 0.12, green: 0.58, blue: 0.35))
                                    Text("Giai đoạn hiện tại: \(currentStage.title)")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundColor(Color(red: 0.10, green: 0.48, blue: 0.28))
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color(red: 0.90, green: 0.97, blue: 0.93))
                                .clipShape(Capsule())
                            }

                            Button {
                                #if canImport(UIKit)
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                #endif
                                if store.isFasting {
                                    store.endFast(at: now)
                                } else {
                                    store.startFast(at: now)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: store.isFasting ? "stop.circle.fill" : "play.circle.fill")
                                    Text(store.isFasting ? "Kết thúc & Mở bữa ăn" : "Bắt đầu nhịn ăn \(store.selectedProtocol.rawValue)")
                                }
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(store.isFasting ? AnyView(Color(red: 0.86, green: 0.26, blue: 0.26)) : AnyView(brandGradient))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                        .padding(18)
                        .background(Color.white.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                        // 4 Biological Stages Timeline
                        VStack(alignment: .leading, spacing: 10) {
                            Text("4 Giai đoạn chuyển hóa sinh học")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)

                            ForEach(FastingBiologicalStage.allCases) { stage in
                                let isCurrent = store.isFasting && stage == currentStage
                                HStack(alignment: .top, spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(isCurrent ? Color(red: 0.14, green: 0.62, blue: 0.36) : Color(red: 0.91, green: 0.97, blue: 0.93))
                                            .frame(width: 36, height: 36)
                                        Image(systemName: stage.icon)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(isCurrent ? .white : Color(red: 0.14, green: 0.56, blue: 0.34))
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(stage.title)
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(AppColors.textPrimary)
                                            Spacer()
                                            Text(stage.hourRangeLabel)
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(Color(red: 0.12, green: 0.54, blue: 0.32))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                                                .clipShape(Capsule())
                                        }
                                        Text(stage.description)
                                            .font(.system(size: 12))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                }
                                .padding(12)
                                .background(Color.white.opacity(0.95))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(isCurrent ? Color(red: 0.16, green: 0.64, blue: 0.38) : Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: isCurrent ? 1.6 : 1)
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 26)
                }
            }
        }
        .background {
            ZStack {
                Color(red: 0.96, green: 0.985, blue: 0.97)
                Image("botanical_wallpaper").resizable().scaledToFill().opacity(0.55)
            }
            .ignoresSafeArea()
        }
    }
}
