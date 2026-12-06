//
//  OpenFoodFactsService.swift
//  NutriLens
//
//  Queries the free OpenFoodFacts API v2 for packaged food barcodes not present locally.
//

import Foundation

public final class OpenFoodFactsService: @unchecked Sendable {
    public static let shared = OpenFoodFactsService()

    private let session: URLSession

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 6
            config.timeoutIntervalForResource = 8
            self.session = URLSession(configuration: config)
        }
    }

    public func fetchProduct(barcode: BarcodeValue) async -> PackagedFood? {
        let code = barcode.normalizedValue
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.setValue("NutriLens-iOS/1.0 (https://github.com/Quyens/Nutrilens)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            let decoded = try JSONDecoder().decode(OFFResponse.self, from: data)
            guard decoded.status == 1, let product = decoded.product else {
                return nil
            }
            return mapToPackagedFood(product, barcode: barcode)
        } catch {
            return nil
        }
    }

    private func mapToPackagedFood(_ product: OFFProduct, barcode: BarcodeValue) -> PackagedFood? {
        let rawName = [product.productNameVi, product.productName, product.genericName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        guard let name = rawName else { return nil }

        let brand = product.brands?.split(separator: ",").first.map {
            String($0).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let n = product.nutriments
        let kcal = n?.energyKcal100g ?? ((n?.energy100g ?? 0) / 4.184)
        let nutrition = PackagedFoodNutrition(
            calories: max(0, kcal),
            proteinGrams: max(0, n?.proteins100g ?? 0),
            carbGrams: max(0, n?.carbohydrates100g ?? 0),
            fatGrams: max(0, n?.fat100g ?? 0),
            fiberGrams: n?.fiber100g,
            sodiumMg: n?.sodium100g.map { $0 * 1000.0 },
            sugarGrams: n?.sugars100g,
            basis: .per100g
        )

        return PackagedFood(
            barcode: barcode.normalizedValue,
            rawBarcode: barcode.rawValue,
            barcodeType: barcode.type,
            productName: name,
            brand: brand,
            category: "OpenFoodFacts",
            serving: PackagedFoodServing(servingSize: 100, servingUnit: "g", servingGramsEquivalent: 100),
            nutrition: nutrition,
            ingredientText: product.ingredientsTextVi ?? product.ingredientsText,
            verificationStatus: .partial,
            lastScannedAt: Date(),
            notes: "Nguồn: OpenFoodFacts API v2 (100g)"
        )
    }
}

private struct OFFResponse: Decodable {
    let status: Int?
    let product: OFFProduct?
}

private struct OFFProduct: Decodable {
    let productName: String?
    let productNameVi: String?
    let genericName: String?
    let brands: String?
    let ingredientsText: String?
    let ingredientsTextVi: String?
    let nutriments: OFFNutriments?

    enum CodingKeys: String, CodingKey {
        case productName = "product_name"
        case productNameVi = "product_name_vi"
        case genericName = "generic_name"
        case brands
        case ingredientsText = "ingredients_text"
        case ingredientsTextVi = "ingredients_text_vi"
        case nutriments
    }
}

private struct OFFNutriments: Decodable {
    let energyKcal100g: Double?
    let energy100g: Double?
    let proteins100g: Double?
    let carbohydrates100g: Double?
    let fat100g: Double?
    let fiber100g: Double?
    let sodium100g: Double?
    let sugars100g: Double?

    enum CodingKeys: String, CodingKey {
        case energyKcal100g = "energy-kcal_100g"
        case energy100g = "energy_100g"
        case proteins100g = "proteins_100g"
        case carbohydrates100g = "carbohydrates_100g"
        case fat100g = "fat_100g"
        case fiber100g = "fiber_100g"
        case sodium100g = "sodium_100g"
        case sugars100g = "sugars_100g"
    }
}
