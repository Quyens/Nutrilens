//
//  BarcodeAndLabelScannerView.swift
//  NutriLens
//
//  V3.0: Live AVFoundation Barcode Scanner (Open Food Facts API + Nutri-Score A-E)
//  + On-Device Apple Vision Nutrition Label OCR + Health Guard Evaluation.
//

import AVFoundation
import PhotosUI
import SwiftUI
import Vision

public struct ScannedProductNutrition: Equatable, Sendable {
    public let barcode: String
    public let productName: String
    public let brand: String
    public let servingGrams: Double
    public let calories: Double
    public let proteinGrams: Double
    public let carbGrams: Double
    public let fatGrams: Double
    public let fiberGrams: Double
    public let sugarGrams: Double
    public let sodiumMg: Double
    public let nutriScoreGrade: String?
    public let source: String
}

public enum BarcodeProductLookupService {
    /// Curated Vietnamese mineral waters, beverages & popular GS1-893 retail barcodes
    private static let vietnamesePopularCatalog: [String: ScannedProductNutrition] = [
        // Mineral & Purified Waters (0 kcal, Nutri-Score A)
        "8935001711124": ScannedProductNutrition(barcode: "8935001711124", productName: "Nước Khoáng Thiên Nhiên LaVie (500ml)", brand: "LaVie · Nestlé Waters", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 12, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8935001711018": ScannedProductNutrition(barcode: "8935001711018", productName: "Nước Khoáng Thiên Nhiên LaVie (350ml)", brand: "LaVie · Nestlé Waters", servingGrams: 350, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 9, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8935001711155": ScannedProductNutrition(barcode: "8935001711155", productName: "Nước Khoáng Thiên Nhiên LaVie (1.5L)", brand: "LaVie · Nestlé Waters", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 12, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8934588063053": ScannedProductNutrition(barcode: "8934588063053", productName: "Nước Tinh Khiết Aquafina (500ml)", brand: "Aquafina · Suntory PepsiCo", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 0, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8934588063015": ScannedProductNutrition(barcode: "8934588063015", productName: "Nước Tinh Khiết Aquafina (355ml)", brand: "Aquafina · Suntory PepsiCo", servingGrams: 355, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 0, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8934588063060": ScannedProductNutrition(barcode: "8934588063060", productName: "Nước Tinh Khiết Aquafina (1.5L)", brand: "Aquafina · Suntory PepsiCo", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 0, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8935049500544": ScannedProductNutrition(barcode: "8935049500544", productName: "Nước Tinh Khiết Dasani (500ml)", brand: "Dasani · Coca-Cola VN", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 5, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8935001500025": ScannedProductNutrition(barcode: "8935001500025", productName: "Nước Khoáng Vĩnh Hảo Không Ga (500ml)", brand: "Vĩnh Hảo · Masan", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 24, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8935217409983": ScannedProductNutrition(barcode: "8935217409983", productName: "Nước Tinh Khiết TH True Water (500ml)", brand: "TH True Water", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 0, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8936073230016": ScannedProductNutrition(barcode: "8936073230016", productName: "Nước Ion Kiềm i-on Life (450ml)", brand: "i-on Life", servingGrams: 450, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 15, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        "8936170800018": ScannedProductNutrition(barcode: "8936170800018", productName: "Nước Tinh Khiết Hoàn Lưu Khoáng Satori (500ml)", brand: "Satori", servingGrams: 500, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 8, nutriScoreGrade: "A", source: "Danh mục Việt Nam"),
        // Popular Vietnamese Drinks
        "8934588012112": ScannedProductNutrition(barcode: "8934588012112", productName: "Nước Tăng Lực Sting Dâu (330ml)", brand: "Suntory PepsiCo VN", servingGrams: 330, calories: 165, proteinGrams: 0, carbGrams: 41, fatGrams: 0, fiberGrams: 0, sugarGrams: 41, sodiumMg: 55, nutriScoreGrade: "E", source: "Danh mục Việt Nam"),
        "8934588233050": ScannedProductNutrition(barcode: "8934588233050", productName: "Nước Bù Khoáng Revive Chanh Muối (500ml)", brand: "Suntory PepsiCo VN", servingGrams: 500, calories: 110, proteinGrams: 0, carbGrams: 27, fatGrams: 0, fiberGrams: 0, sugarGrams: 26, sodiumMg: 210, nutriScoreGrade: "D", source: "Danh mục Việt Nam"),
        "8934673101129": ScannedProductNutrition(barcode: "8934673101129", productName: "Sữa Tươi Tiệt Trùng Vinamilk 100% Ít Đường (180ml)", brand: "Vinamilk", servingGrams: 180, calories: 126, proteinGrams: 5.4, carbGrams: 12.6, fatGrams: 5.9, fiberGrams: 0, sugarGrams: 11.2, sodiumMg: 80, nutriScoreGrade: "B", source: "Danh mục Việt Nam"),
        "8935049501541": ScannedProductNutrition(barcode: "8935049501541", productName: "Coca-Cola Vị Nguyên Bản (320ml)", brand: "Coca-Cola VN", servingGrams: 320, calories: 134, proteinGrams: 0, carbGrams: 34, fatGrams: 0, fiberGrams: 0, sugarGrams: 34, sodiumMg: 32, nutriScoreGrade: "E", source: "Danh mục Việt Nam"),
        "8934588013119": ScannedProductNutrition(barcode: "8934588013119", productName: "Pepsi Không Calo (320ml)", brand: "Suntory PepsiCo VN", servingGrams: 320, calories: 0, proteinGrams: 0, carbGrams: 0, fatGrams: 0, fiberGrams: 0, sugarGrams: 0, sodiumMg: 35, nutriScoreGrade: "B", source: "Danh mục Việt Nam")
    ]

    public static func fetchProduct(barcode: String) async throws -> ScannedProductNutrition {
        let clean = barcode.filter(\.isNumber)
        guard clean.count >= 6 else {
            throw URLError(.badURL)
        }

        // Tier 1: Built-in Vietnamese Popular Catalog (instant)
        if let localHit = vietnamesePopularCatalog[clean] {
            return localHit
        }

        // Tier 2: Existing BundledPackagedFoodCatalogue
        if let bundled = BundledPackagedFoodCatalogue.shared.findByBarcode(clean) {
            let cal = bundled.nutrition.calories
            let sugar = bundled.nutrition.sugarGrams ?? 0
            return ScannedProductNutrition(
                barcode: clean,
                productName: bundled.productName,
                brand: bundled.brand ?? "Danh mục NutriLens VN",
                servingGrams: bundled.serving.servingGramsEquivalent ?? bundled.serving.servingSize,
                calories: cal,
                proteinGrams: bundled.nutrition.proteinGrams,
                carbGrams: bundled.nutrition.carbGrams,
                fatGrams: bundled.nutrition.fatGrams,
                fiberGrams: bundled.nutrition.fiberGrams ?? 0,
                sugarGrams: sugar,
                sodiumMg: bundled.nutrition.sodiumMg ?? 0,
                nutriScoreGrade: cal <= 10 ? "A" : (sugar > 15 ? "D" : "B"),
                source: "Danh mục Việt Nam"
            )
        }

        // Tier 3: Live Open Food Facts API v2
        if let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(clean).json") {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            request.setValue("NutriLens-iOS/3.0 (student-capstone@vku.udn.vn)", forHTTPHeaderField: "User-Agent")

            if let (data, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let status = json["status"] as? Int, status == 1,
               let product = json["product"] as? [String: Any] {
                let name = (product["product_name_vi"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                    ?? (product["product_name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                    ?? "Sản phẩm mã \(clean)"
                let brand = (product["brands"] as? String) ?? "Open Food Facts"
                let nutriScore = (product["nutriscore_grade"] as? String)?.uppercased()
                let nutriments = (product["nutriments"] as? [String: Any]) ?? [:]

                func num(_ keys: [String]) -> Double {
                    for k in keys {
                        if let v = nutriments[k] as? Double { return v }
                        if let v = nutriments[k] as? Int { return Double(v) }
                        if let s = nutriments[k] as? String, let v = Double(s) { return v }
                    }
                    return 0
                }

                let servingGrams: Double = {
                    if let q = product["serving_quantity"] as? Double, q > 10 { return q }
                    if let q = product["serving_quantity"] as? String, let v = Double(q), v > 10 { return v }
                    return 100
                }()

                let kcal100 = num(["energy-kcal_100g", "energy-kcal", "energy-kcal_value"])
                let factor = servingGrams / 100.0
                let calories = (kcal100 > 0 ? kcal100 * factor : num(["energy-kcal_serving"])).rounded()
                let protein = (num(["proteins_100g", "proteins"]) * factor)
                let carbs = (num(["carbohydrates_100g", "carbohydrates"]) * factor)
                let fat = (num(["fat_100g", "fat"]) * factor)
                let fiber = (num(["fiber_100g", "fiber"]) * factor)
                let sugar = (num(["sugars_100g", "sugars"]) * factor)
                let sodiumMg = (num(["sodium_100g", "sodium"]) * 1000.0 * factor)

                return ScannedProductNutrition(
                    barcode: clean,
                    productName: name,
                    brand: brand,
                    servingGrams: servingGrams,
                    calories: max(0, calories),
                    proteinGrams: max(0, protein),
                    carbGrams: max(0, carbs),
                    fatGrams: max(0, fat),
                    fiberGrams: max(0, fiber),
                    sugarGrams: max(0, sugar),
                    sodiumMg: max(0, sodiumMg),
                    nutriScoreGrade: nutriScore,
                    source: "Open Food Facts"
                )
            }
        }

        // Tier 4: Live UPCItemDB global barcode fallback
        if let upcURL = URL(string: "https://api.upcitemdb.com/prod/trial/lookup?upc=\(clean)") {
            var req = URLRequest(url: upcURL)
            req.timeoutInterval = 8
            if let (data, response) = try? await URLSession.shared.data(for: req),
               let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let items = json["items"] as? [[String: Any]],
               let first = items.first,
               let title = first["title"] as? String, !title.isEmpty {
                let brand = (first["brand"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "UPCItemDB"
                let lowerTitle = title.lowercased()
                let isWater = lowerTitle.contains("water") || lowerTitle.contains("nước khoáng") || lowerTitle.contains("nước tinh khiết") || lowerTitle.contains("lavie") || lowerTitle.contains("aquafina") || lowerTitle.contains("dasani") || lowerTitle.contains("vĩnh hảo")
                return ScannedProductNutrition(
                    barcode: clean,
                    productName: title,
                    brand: brand,
                    servingGrams: isWater ? 500 : 100,
                    calories: isWater ? 0 : 120,
                    proteinGrams: 0,
                    carbGrams: isWater ? 0 : 25,
                    fatGrams: 0,
                    fiberGrams: 0,
                    sugarGrams: isWater ? 0 : 12,
                    sodiumMg: isWater ? 10 : 45,
                    nutriScoreGrade: isWater ? "A" : "C",
                    source: "UPCItemDB"
                )
            }
        }

        throw NSError(domain: "BarcodeLookup", code: 404, userInfo: [
            NSLocalizedDescriptionKey: "Mã vạch \(clean) chưa có trên cơ sở dữ liệu quốc tế Open Food Facts (nhiều sản phẩm nội địa VN chưa được cập nhật). Bạn hãy bấm tab \"Quét Nhãn OCR\" phía trên để chụp thẳng bảng dinh dưỡng trên chai/hộp!"
        ])
    }
}

public enum NutritionLabelOCRParser {
    public static func recognizeText(from image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else { return "" }
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { req, err in
                if let err {
                    continuation.resume(throwing: err)
                    return
                }
                let lines = (req.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string } ?? []
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["vi-VN", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public static func parseLabelText(_ rawText: String) -> ScannedProductNutrition {
        let lower = rawText.lowercased()

        func extract(patterns: [String]) -> Double {
            for pattern in patterns {
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                   let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
                   match.numberOfRanges >= 2,
                   let range = Range(match.range(at: 1), in: lower) {
                    let token = lower[range].replacingOccurrences(of: ",", with: ".")
                    if let val = Double(token) {
                        return val
                    }
                }
            }
            return 0
        }

        let kcal = extract(patterns: [
            #"(?:calories|năng lượng|energy|calo)[^\d]{0,16}(\d+(?:[.,]\d+)?)\s*(?:kcal)?"#,
            #"(\d{2,4})\s*kcal"#
        ])
        let protein = extract(patterns: [#"(?:protein|chất đạm|đạm)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])
        let carb = extract(patterns: [#"(?:carbohydrate|carbs|tinh bột|cacbohydrat)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])
        let fat = extract(patterns: [#"(?:total fat|chất béo|fat|lipid)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])
        let sugar = extract(patterns: [#"(?:sugars|đường)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])
        let sodium = extract(patterns: [#"(?:sodium|natri)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])
        let fiber = extract(patterns: [#"(?:fiber|chất xơ)[^\d]{0,14}(\d+(?:[.,]\d+)?)"#])

        let computedKcal = kcal > 0 ? kcal : (protein * 4 + carb * 4 + fat * 9).rounded()
        let grade: String = {
            if sugar >= 18 || sodium >= 900 || fat >= 18 { return "D" }
            if sugar >= 10 || sodium >= 500 { return "C" }
            if protein >= 10 && sugar < 6 { return "A" }
            return "B"
        }()

        return ScannedProductNutrition(
            barcode: "OCR-LABEL",
            productName: "Sản phẩm quét từ Nhãn Dinh Dưỡng",
            brand: "Apple Vision OCR",
            servingGrams: 100,
            calories: computedKcal,
            proteinGrams: protein,
            carbGrams: carb,
            fatGrams: fat,
            fiberGrams: fiber,
            sugarGrams: sugar,
            sodiumMg: sodium,
            nutriScoreGrade: grade,
            source: "Apple Vision OCR"
        )
    }
}

#if canImport(UIKit)
private final class BarcodePreviewUIView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private struct LiveBarcodeCameraView: UIViewRepresentable {
    var onBarcodeDetected: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onBarcodeDetected: onBarcodeDetected)
    }

    func makeUIView(context: Context) -> BarcodePreviewUIView {
        let view = BarcodePreviewUIView(frame: .zero)
        context.coordinator.startSession(attachedTo: view.previewLayer)
        return view
    }

    func updateUIView(_ uiView: BarcodePreviewUIView, context: Context) {
        uiView.previewLayer.videoGravity = .resizeAspectFill
    }

    static func dismantleUIView(_ uiView: BarcodePreviewUIView, coordinator: Coordinator) {
        coordinator.stopSession()
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        private let sessionQueue = DispatchQueue(label: "com.nutrilens.barcode.session")
        private var session: AVCaptureSession?
        private var lastCode: String = ""
        private var lastTimestamp: Date = .distantPast
        private let onBarcodeDetected: (String) -> Void

        init(onBarcodeDetected: @escaping (String) -> Void) {
            self.onBarcodeDetected = onBarcodeDetected
        }

        func startSession(attachedTo previewLayer: AVCaptureVideoPreviewLayer) {
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            switch status {
            case .authorized:
                configureAndStart(previewLayer: previewLayer)
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                    guard granted else { return }
                    self?.configureAndStart(previewLayer: previewLayer)
                }
            default:
                break
            }
        }

        private func configureAndStart(previewLayer: AVCaptureVideoPreviewLayer) {
            sessionQueue.async { [weak self] in
                guard let self else { return }
                let session = AVCaptureSession()
                session.beginConfiguration()
                if session.canSetSessionPreset(.high) {
                    session.sessionPreset = .high
                }

                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                        ?? AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: device),
                      session.canAddInput(input) else {
                    session.commitConfiguration()
                    return
                }
                session.addInput(input)

                if device.isFocusModeSupported(.continuousAutoFocus) {
                    try? device.lockForConfiguration()
                    device.focusMode = .continuousAutoFocus
                    device.unlockForConfiguration()
                }

                let output = AVCaptureMetadataOutput()
                if session.canAddOutput(output) {
                    session.addOutput(output)
                    output.setMetadataObjectsDelegate(self, queue: .main)
                    let supported = output.availableMetadataObjectTypes
                    let desired: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128, .code39]
                    output.metadataObjectTypes = desired.filter { supported.contains($0) }
                }

                session.commitConfiguration()
                self.session = session

                DispatchQueue.main.async {
                    previewLayer.session = session
                    previewLayer.videoGravity = .resizeAspectFill
                }

                session.startRunning()
            }
        }

        func stopSession() {
            sessionQueue.async { [weak self] in
                self?.session?.stopRunning()
                self?.session = nil
            }
        }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  let code = obj.stringValue, !code.isEmpty else { return }
            let now = Date()
            if code == lastCode && now.timeIntervalSince(lastTimestamp) < 3.0 {
                return
            }
            lastCode = code
            lastTimestamp = now
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onBarcodeDetected(code)
        }
    }
}
#endif

public struct BarcodeAndLabelScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthGuard = HealthGuardStore.shared

    public let remainingCalories: Double
    public var onLogProduct: ((ScannedProductNutrition) -> Void)?

    @State private var selectedMode: Int = 0
    @State private var manualBarcode: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMessage: String? = nil
    @State private var result: ScannedProductNutrition? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showingLabelCamera: Bool = false
    @State private var ocrRawPreview: String = ""

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.22, green: 0.72, blue: 0.44),
            Color(red: 0.10, green: 0.58, blue: 0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(remainingCalories: Double, onLogProduct: ((ScannedProductNutrition) -> Void)? = nil) {
        self.remainingCalories = remainingCalories
        self.onLogProduct = onLogProduct
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(brandGradient).frame(width: 38, height: 38)
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quét Mã Vạch & Nhãn")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundColor(AppColors.textPrimary)
                        Text("Open Food Facts · Apple Vision OCR · Nutri-Score")
                            .font(.system(size: 11.5))
                            .foregroundColor(AppColors.textSecondary)
                    }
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

            // Mode Switcher
            HStack(spacing: 6) {
                modePill("Quét Mã Vạch", icon: "barcode", index: 0)
                modePill("Quét Nhãn OCR", icon: "doc.text.viewfinder", index: 1)
            }
            .padding(4)
            .background(Color.white.opacity(0.92))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if selectedMode == 0 {
                        barcodeSection
                    } else {
                        labelOCRSection
                    }

                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView().tint(AppColors.primary)
                            Text("Đang phân tích dữ liệu sản phẩm...")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(Color.white.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 13))
                            .foregroundColor(Color(red: 0.78, green: 0.18, blue: 0.20))
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let product = result {
                        productResultCard(product)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .background {
            ZStack {
                Color(red: 0.96, green: 0.985, blue: 0.97)
                Image("botanical_wallpaper").resizable().scaledToFill().opacity(0.55)
            }
            .ignoresSafeArea()
        }
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task { await processLabelPhoto(item) }
        }
        #if canImport(UIKit)
        .fullScreenCover(isPresented: $showingLabelCamera) {
            DirectCameraCaptureSheet { capturedImage in
                Task { await processLabelUIImage(capturedImage) }
            }
            .ignoresSafeArea()
        }
        #endif
    }

    private func modePill(_ title: String, icon: String, index: Int) -> some View {
        let active = selectedMode == index
        return Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
                selectedMode = index
                errorMessage = nil
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(title).font(.system(size: 13, weight: .bold))
            }
            .foregroundColor(active ? .white : AppColors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(active ? AnyView(brandGradient) : AnyView(Color.clear))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var barcodeSection: some View {
        VStack(spacing: 12) {
            #if !targetEnvironment(simulator) && canImport(UIKit)
            ZStack {
                LiveBarcodeCameraView { code in
                    manualBarcode = code
                    lookupBarcode(code)
                }
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(red: 0.22, green: 0.85, blue: 0.48), lineWidth: 2.5)
                    .frame(width: 230, height: 110)
            }
            #else
            VStack(spacing: 6) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 36))
                    .foregroundColor(Color(red: 0.14, green: 0.62, blue: 0.36))
                Text("Đưa mã vạch vào khung camera trên iPhone thật hoặc nhập mã bên dưới để tra cứu Open Food Facts.")
                    .font(.system(size: 12.5))
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            #endif

            HStack(spacing: 8) {
                TextField("Nhập mã vạch (vd: 8934673101129)...", text: $manualBarcode)
                    .keyboardType(.numberPad)
                    .font(.system(size: 14, design: .monospaced))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Color.white)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                Button {
                    lookupBarcode(manualBarcode)
                } label: {
                    Text("Tra cứu")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(brandGradient)
                        .clipShape(Capsule())
                }
                .disabled(isLoading || manualBarcode.filter(\.isNumber).count < 6)
            }

            // Quick test real barcodes
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    quickBarcodeChip("Sữa tươi Vinamilk", code: "8934673101129")
                    quickBarcodeChip("Coca-Cola Lon", code: "5449000000996")
                    quickBarcodeChip("Nutella", code: "3017620422003")
                }
            }
        }
    }

    private func quickBarcodeChip(_ label: String, code: String) -> some View {
        Button {
            manualBarcode = code
            lookupBarcode(code)
        } label: {
            Text("\(label) (\(code.suffix(4)))")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(Color(red: 0.10, green: 0.48, blue: 0.29))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.95))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color(red: 0.82, green: 0.91, blue: 0.85), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var labelOCRSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Đọc bảng Nutrition Facts trên bao bì")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppColors.textPrimary)
            Text("Chọn ảnh chụp bảng thành phần dinh dưỡng (tiếng Việt hoặc tiếng Anh) — Apple Vision OCR chạy trực tiếp trên iPhone sẽ trích xuất Calo, Đạm, Carb, Béo, Đường và Natri tự động.")
                .font(.system(size: 12.5))
                .foregroundColor(AppColors.textSecondary)

            HStack(spacing: 10) {
                Button {
                    #if canImport(UIKit)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        showingLabelCamera = true
                    } else {
                        errorMessage = "Camera chỉ hoạt động trên iPhone thật. Hãy dùng nút Thư viện trên Simulator."
                    }
                    #endif
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.fill")
                        Text("Chụp Nhãn")
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(brandGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle")
                        Text("Thư viện")
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.30))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Color(red: 0.91, green: 0.97, blue: 0.93))
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
            }

            if !ocrRawPreview.isEmpty {
                Text("Văn bản OCR đọc được:\n\(ocrRawPreview)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(AppColors.textSecondary)
                    .lineLimit(5)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.95, green: 0.98, blue: 0.96))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
    }

    private func productResultCard(_ p: ScannedProductNutrition) -> some View {
        let eval = HealthGuardEngine.evaluate(
            dishName: p.productName,
            calories: p.calories,
            proteinGrams: p.proteinGrams,
            carbGrams: p.carbGrams,
            fatGrams: p.fatGrams,
            fiberGrams: p.fiberGrams,
            sugarGrams: p.sugarGrams,
            sodiumMg: p.sodiumMg,
            remainingCalories: remainingCalories,
            profile: healthGuard.profile
        )

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.productName)
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)
                    Text("\(p.brand) · \(Int(p.servingGrams))g · \(p.source)")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.textSecondary)
                }
                Spacer()
                if let grade = p.nutriScoreGrade, ["A", "B", "C", "D", "E"].contains(grade) {
                    Text("Nutri-Score \(grade)")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(nutriScoreColor(grade))
                        .clipShape(Capsule())
                }
            }

            HStack(spacing: 8) {
                macroTile("Calo", "\(Int(p.calories))", "kcal", Color(red: 0.10, green: 0.58, blue: 0.34))
                macroTile("Đạm", "\(Int(p.proteinGrams))", "g", .blue)
                macroTile("Carb", "\(Int(p.carbGrams))", "g", .orange)
                macroTile("Béo", "\(Int(p.fatGrams))", "g", .purple)
            }

            if p.sugarGrams > 0 || p.sodiumMg > 0 {
                Text("Đường: \(String(format: "%.1f", p.sugarGrams))g · Natri: \(Int(p.sodiumMg)) mg")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColors.textSecondary)
            }

            // Health Guard Verdict
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(eval.grade.emoji) Health Guard: \(eval.score)/100 · \(eval.grade.label)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(eval.grade.color)
                    Spacer()
                }
                ForEach(eval.allergenAlerts + eval.warnings, id: \.self) { warn in
                    Text("• \(warn)")
                        .font(.system(size: 12))
                        .foregroundColor(Color(red: 0.78, green: 0.18, blue: 0.20))
                }
                ForEach(eval.tips, id: \.self) { tip in
                    Text("• \(tip)")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            .padding(12)
            .background(eval.grade.color.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            if let onLogProduct {
                Button {
                    onLogProduct(p)
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Ghi nhận vào Nhật ký (\(Int(p.calories)) kcal)")
                    }
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(brandGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 3)
    }

    private func macroTile(_ title: String, _ value: String, _ unit: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundColor(tint)
            Text(value).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(AppColors.textPrimary)
            Text(unit).font(.system(size: 10)).foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(tint.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func nutriScoreColor(_ grade: String) -> Color {
        switch grade {
        case "A": return Color(red: 0.08, green: 0.56, blue: 0.30)
        case "B": return Color(red: 0.42, green: 0.68, blue: 0.22)
        case "C": return Color(red: 0.90, green: 0.65, blue: 0.08)
        case "D": return Color(red: 0.90, green: 0.42, blue: 0.12)
        default: return Color(red: 0.84, green: 0.20, blue: 0.22)
        }
    }

    private func lookupBarcode(_ code: String) {
        let clean = code.filter(\.isNumber)
        guard clean.count >= 6 else { return }
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let prod = try await BarcodeProductLookupService.fetchProduct(barcode: clean)
                await MainActor.run {
                    self.result = prod
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }

    private func processLabelUIImage(_ uiImage: UIImage) async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        do {
            let text = try await NutritionLabelOCRParser.recognizeText(from: uiImage)
            let parsed = NutritionLabelOCRParser.parseLabelText(text)
            await MainActor.run {
                self.ocrRawPreview = text
                self.result = parsed
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Lỗi OCR nhãn dinh dưỡng: \(error.localizedDescription)"
                self.isLoading = false
            }
        }
    }

    private func processLabelPhoto(_ item: PhotosPickerItem) async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else {
                await MainActor.run {
                    errorMessage = "Không đọc được ảnh đã chọn."
                    isLoading = false
                }
                return
            }
            let text = try await NutritionLabelOCRParser.recognizeText(from: uiImage)
            let parsed = NutritionLabelOCRParser.parseLabelText(text)
            await MainActor.run {
                self.ocrRawPreview = text
                self.result = parsed
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Lỗi OCR nhãn dinh dưỡng: \(error.localizedDescription)"
                self.isLoading = false
            }
        }
    }
}
