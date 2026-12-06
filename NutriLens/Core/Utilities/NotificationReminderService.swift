//
//  NotificationReminderService.swift
//  NutriLens
//
//  Schedules or cancels local daily meal and hydration reminders via UNUserNotificationCenter.
//

import Foundation
import UserNotifications

public enum NotificationReminderService {
    private static let reminderIDs = [
        "com.nutrilens.reminder.lunch",
        "com.nutrilens.reminder.water",
        "com.nutrilens.reminder.dinner"
    ]

    public static func syncReminderPreference(enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: reminderIDs)

        guard enabled else { return }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }

        let schedule: [(id: String, hour: Int, minute: Int, title: String, body: String)] = [
            ("com.nutrilens.reminder.lunch", 11, 30, "Đến giờ bữa trưa!", "Chụp ảnh bữa trưa cùng NutriLens để theo dõi calo hôm nay nhé."),
            ("com.nutrilens.reminder.water", 15, 0, "Nhắc uống nước", "Đừng quên bổ sung nước lọc để đạt mục tiêu mỗi ngày."),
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
