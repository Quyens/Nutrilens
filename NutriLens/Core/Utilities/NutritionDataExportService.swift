//
//  NutritionDataExportService.swift
//  NutriLens
//
//  Exports local MealRecord history from SwiftData to UTF-8 CSV or JSON files.
//

import Foundation

public enum ExportFileFormat: String, CaseIterable, Sendable {
    case csv = "CSV"
    case json = "JSON"
}

public enum NutritionDataExportService {
    /// Exports meals to a temporary file URL ready for ShareLink / UIActivityViewController.
    public static func exportMeals(_ meals: [MealRecord], format: ExportFileFormat) throws -> URL {
        let formatter = ISO8601DateFormatter()
        let dateStamp = String(formatter.string(from: Date()).prefix(10))
        let ext = format == .csv ? "csv" : "json"
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("NutriLens_NhatKy_\(dateStamp).\(ext)")

        switch format {
        case .csv:
            // UTF-8 BOM ensures Excel/Numbers display Vietnamese diacritics cleanly.
            var lines = ["\u{FEFF}Thoi_gian,Bua_an,Ten_mon,Khoi_luong_g,Calo_kcal,Dam_g,Carb_g,Beo_g,Xo_g,Ghi_chu"]
            for meal in meals.sorted(by: { $0.timestamp > $1.timestamp }) {
                let ts = formatter.string(from: meal.timestamp)
                let note = escapeCSV(meal.notes ?? "")
                if meal.items.isEmpty {
                    lines.append("\(ts),\(escapeCSV(meal.mealType.rawValue)),,0,0,0,0,0,0,\(note)")
                } else {
                    for item in meal.items {
                        let row = [
                            ts,
                            escapeCSV(meal.mealType.rawValue),
                            escapeCSV(item.vietnameseName),
                            String(format: "%.1f", item.servingSizeGrams),
                            String(format: "%.1f", item.calories),
                            String(format: "%.1f", item.proteinGrams),
                            String(format: "%.1f", item.carbGrams),
                            String(format: "%.1f", item.fatGrams),
                            String(format: "%.1f", item.fiberGrams),
                            note
                        ].joined(separator: ",")
                        lines.append(row)
                    }
                }
            }
            try lines.joined(separator: "\n").write(to: fileURL, atomically: true, encoding: .utf8)

        case .json:
            let payload = meals.sorted(by: { $0.timestamp > $1.timestamp }).map { meal in
                ExportMealDTO(
                    id: meal.id,
                    timestamp: meal.timestamp,
                    mealType: meal.mealType.rawValue,
                    notes: meal.notes,
                    totalCalories: meal.totalCalories,
                    items: meal.items.map { item in
                        ExportFoodItemDTO(
                            name: item.vietnameseName,
                            servingSizeGrams: item.servingSizeGrams,
                            calories: item.calories,
                            proteinGrams: item.proteinGrams,
                            carbGrams: item.carbGrams,
                            fatGrams: item.fatGrams,
                            fiberGrams: item.fiberGrams
                        )
                    }
                )
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(payload)
            try data.write(to: fileURL, options: .atomic)
        }

        return fileURL
    }

    private static func escapeCSV(_ value: String) -> String {
        let cleaned = value.replacingOccurrences(of: "\"", with: "\"\"")
        if cleaned.contains(",") || cleaned.contains("\"") || cleaned.contains("\n") {
            return "\"\(cleaned)\""
        }
        return cleaned
    }
}

private struct ExportMealDTO: Encodable {
    let id: UUID
    let timestamp: Date
    let mealType: String
    let notes: String?
    let totalCalories: Double
    let items: [ExportFoodItemDTO]
}

private struct ExportFoodItemDTO: Encodable {
    let name: String
    let servingSizeGrams: Double
    let calories: Double
    let proteinGrams: Double
    let carbGrams: Double
    let fatGrams: Double
    let fiberGrams: Double
}
