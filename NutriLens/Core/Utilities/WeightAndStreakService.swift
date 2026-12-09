//
//  WeightAndStreakService.swift
//  NutriLens
//
//  Manages local Weight Logs (BMI / BMR / TDEE calculations) and Daily Logging Streak (🔥)
//  with optional sync to NutriLens V2.0 FastAPI backend.
//

import Foundation

public struct WeightLogEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let weightKg: Double
    public let heightCm: Double
    public let recordedAt: Date
    public let note: String?

    public init(id: UUID = UUID(), weightKg: Double, heightCm: Double = 168.0, recordedAt: Date = Date(), note: String? = nil) {
        self.id = id
        self.weightKg = weightKg
        self.heightCm = heightCm
        self.recordedAt = recordedAt
        self.note = note
    }

    public var bmi: Double {
        let h = max(0.8, heightCm / 100.0)
        return ((weightKg / (h * h)) * 10).rounded() / 10
    }

    public var bmiCategory: String {
        switch bmi {
        case ..<18.5: return "Thiếu cân"
        case 18.5..<23.0: return "Bình thường"
        case 23.0..<25.0: return "Thừa cân"
        default: return "Béo phì"
        }
    }
}

public enum WeightAndStreakService {
    private static let weightsKey = "nutrilens.v2.weight_logs"
    private static let streakDatesKey = "nutrilens.v2.logged_day_keys"

    public static func loadWeightLogs() -> [WeightLogEntry] {
        guard let data = UserDefaults.standard.data(forKey: weightsKey),
              let items = try? JSONDecoder().decode([WeightLogEntry].self, from: data) else {
            return []
        }
        return items.sorted { $0.recordedAt < $1.recordedAt }
    }

    public static func saveWeightLog(_ entry: WeightLogEntry) -> [WeightLogEntry] {
        var logs = loadWeightLogs()
        logs.append(entry)
        logs.sort { $0.recordedAt < $1.recordedAt }
        if let data = try? JSONEncoder().encode(logs) {
            UserDefaults.standard.set(data, forKey: weightsKey)
        }
        return logs
    }

    public static func deleteWeightLog(id: UUID) -> [WeightLogEntry] {
        let logs = loadWeightLogs().filter { $0.id != id }
        if let data = try? JSONEncoder().encode(logs) {
            UserDefaults.standard.set(data, forKey: weightsKey)
        }
        return logs
    }

    public static func computeBMR(weightKg: Double, heightCm: Double, age: Int = 22, isMale: Bool = true) -> Int {
        let base = 10.0 * weightKg + 6.25 * heightCm - 5.0 * Double(age)
        return Int((isMale ? base + 5.0 : base - 161.0).rounded())
    }

    public static func computeTDEE(bmr: Int, activityFactor: Double = 1.55) -> Int {
        Int((Double(bmr) * activityFactor).rounded())
    }

    // MARK: - Daily Streak (🔥)

    private static func dayKey(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    public static func markDayLogged(_ date: Date = Date()) -> Int {
        var keys = Set(UserDefaults.standard.stringArray(forKey: streakDatesKey) ?? [])
        keys.insert(dayKey(for: date))
        UserDefaults.standard.set(Array(keys), forKey: streakDatesKey)
        return currentStreak()
    }

    public static func currentStreak(asOf referenceDate: Date = Date()) -> Int {
        let keys = Set(UserDefaults.standard.stringArray(forKey: streakDatesKey) ?? [])
        guard !keys.isEmpty else { return 0 }
        let cal = Calendar.current
        var streak = 0
        var cursor = cal.startOfDay(for: referenceDate)

        // If today hasn't been logged yet, allow streak anchored to yesterday
        if !keys.contains(dayKey(for: cursor)) {
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: cursor),
                  keys.contains(dayKey(for: yesterday)) else {
                return 0
            }
            cursor = yesterday
        }

        while keys.contains(dayKey(for: cursor)) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }
}
