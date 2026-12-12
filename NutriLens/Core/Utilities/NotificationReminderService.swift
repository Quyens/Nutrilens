//
//  NotificationReminderService.swift
//  NutriLens
//
//  Real event-driven notification system:
//  - Persistent AppNotificationStore (ObservableObject) driving the Home bell badge & Notification Center
//  - UNUserNotificationCenterDelegate enabling real iOS banners even while app is in foreground
//  - Real alerts for Calorie overrun, Hydration goal, AI OOD/low-confidence, Sync errors & daily meal schedule
//

import Foundation
import UserNotifications
import Combine

public enum AppNotificationCategory: String, Codable, Sendable {
    case calorieAlert
    case hydration
    case aiWarning
    case syncIssue
    case reminder
    case achievement

    public var systemIcon: String {
        switch self {
        case .calorieAlert: return "exclamationmark.triangle.fill"
        case .hydration: return "drop.fill"
        case .aiWarning: return "camera.metering.unknown"
        case .syncIssue: return "wifi.exclamationmark"
        case .reminder: return "bell.badge.fill"
        case .achievement: return "checkmark.seal.fill"
        }
    }
}

public struct AppNotificationRecord: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let category: AppNotificationCategory
    public let title: String
    public let body: String
    public let timestamp: Date
    public var isRead: Bool

    public init(
        id: UUID = UUID(),
        category: AppNotificationCategory,
        title: String,
        body: String,
        timestamp: Date = Date(),
        isRead: Bool = false
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.body = body
        self.timestamp = timestamp
        self.isRead = isRead
    }
}

@MainActor
public final class AppNotificationStore: ObservableObject {
    public static let shared = AppNotificationStore()

    private static let storageKey = "nutrilens.v2.app_notifications"
    private static let dedupePrefix = "nutrilens.v2.notif_dedupe."

    @Published public private(set) var items: [AppNotificationRecord] = []

    public var unreadCount: Int {
        items.filter { !$0.isRead }.count
    }

    private init() {
        load()
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([AppNotificationRecord].self, from: data) {
            self.items = decoded.sorted { $0.timestamp > $1.timestamp }
        }
    }

    private func persist() {
        let trimmed = Array(items.prefix(50))
        if let data = try? JSONEncoder().encode(trimmed) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    /// Posts a real in-app notification record AND optionally fires an immediate iOS system notification banner.
    public func post(
        category: AppNotificationCategory,
        title: String,
        body: String,
        dedupeKey: String? = nil,
        sendSystemPush: Bool = true
    ) {
        if let dedupeKey {
            let todayStamp = Self.todayStamp()
            let key = Self.dedupePrefix + dedupeKey
            if UserDefaults.standard.string(forKey: key) == todayStamp {
                return
            }
            UserDefaults.standard.set(todayStamp, forKey: key)
        }

        let record = AppNotificationRecord(category: category, title: title, body: body)
        items.insert(record, at: 0)
        persist()

        if sendSystemPush {
            let isTestEnv = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            guard !isTestEnv else { return }
            Task {
                await NotificationReminderService.deliverImmediateNotification(
                    id: record.id.uuidString,
                    title: title,
                    body: body,
                    delaySeconds: 1.0
                )
            }
        }
    }

    public func markAllRead() {
        guard items.contains(where: { !$0.isRead }) else { return }
        for idx in items.indices {
            items[idx].isRead = true
        }
        persist()
    }

    public func delete(id: UUID) {
        items.removeAll { $0.id == id }
        persist()
    }

    public func clearAll() {
        items.removeAll()
        persist()
    }

    private static func todayStamp() -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }
}

/// Ensures iOS displays real local notification banners + sound even when NutriLens is active in foreground.
public final class AppNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = AppNotificationDelegate()

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound, .list]
    }
}

public enum NotificationReminderService {
    private static let reminderIDs = [
        "com.nutrilens.reminder.breakfast",
        "com.nutrilens.reminder.lunch",
        "com.nutrilens.reminder.water",
        "com.nutrilens.reminder.dinner"
    ]

    public static func configureForegroundDelegate() {
        UNUserNotificationCenter.current().delegate = AppNotificationDelegate.shared
    }

    public static func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    public static func deliverImmediateNotification(
        id: String = UUID().uuidString,
        title: String,
        body: String,
        delaySeconds: TimeInterval = 1.5
    ) async {
        let granted = await requestPermissionIfNeeded()
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1.0, delaySeconds), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    public static func syncReminderPreference(enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: reminderIDs)

        guard enabled else { return }

        let granted = await requestPermissionIfNeeded()
        guard granted else { return }

        let schedule: [(id: String, hour: Int, minute: Int, title: String, body: String)] = [
            ("com.nutrilens.reminder.breakfast", 7, 30, "Chào buổi sáng cùng NutriLens!", "Đừng quên ghi nhận bữa sáng để khởi đầu ngày mới đầy năng lượng."),
            ("com.nutrilens.reminder.lunch", 11, 30, "Đến giờ bữa trưa!", "Chụp ảnh bữa trưa cùng NutriLens để theo dõi calo hôm nay nhé."),
            ("com.nutrilens.reminder.water", 15, 0, "Nhắc uống nước", "Đừng quên bổ sung nước lọc để đạt mục tiêu 2.0L mỗi ngày."),
            ("com.nutrilens.reminder.dinner", 18, 30, "Ghi nhật ký bữa tối", "Hãy lưu lại bữa tối để hoàn thành tổng kết dinh dưỡng hôm nay.")
        ]

        for item in schedule {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default

            var dateComponents = DateComponents()
            dateComponents.hour = item.hour
            dateComponents.minute = item.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}
