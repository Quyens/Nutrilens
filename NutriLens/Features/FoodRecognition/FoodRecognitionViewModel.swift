//
//  FoodRecognitionViewModel.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App.
//  Coordinates the end-to-end AI Food Recognition flow:
//  Camera/Picker -> Two-Stage AI Inference (SSDLite320 + EfficientNet-B0) -> Result Review -> Nutrition Confirmation -> SwiftData Persistence.
//

import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public enum FoodRecognitionStep: Equatable {
    case camera
    case analyzing(stage: String)
    case recognitionResult
    case nutritionReview
    case saving
    case saveSuccess(MealRecord)
    case error(AppError)

    public static func == (lhs: FoodRecognitionStep, rhs: FoodRecognitionStep) -> Bool {
        switch (lhs, rhs) {
        case (.camera, .camera),
             (.recognitionResult, .recognitionResult),
             (.nutritionReview, .nutritionReview),
             (.saving, .saving):
            return true
        case (.analyzing(let a), .analyzing(let b)):
            return a == b
        case (.saveSuccess(let a), .saveSuccess(let b)):
            return a.id == b.id
        case (.error(let a), .error(let b)):
            return a.localizedDescription == b.localizedDescription
        default:
            return false
        }
    }
}

@MainActor
public final class FoodRecognitionViewModel: ObservableObject {
    // Flow state
    @Published public private(set) var currentStep: FoodRecognitionStep = .camera
    @Published public private(set) var capturedImage: UIImage?
    @Published public private(set) var capturedImageData: Data?
    @Published public private(set) var recognitionResult: RecognitionResult?
    @Published public private(set) var activeFoodItem: FoodItem?
    @Published public private(set) var alternativeCandidates: [DetectedFoodCandidate] = []

    // Multi-Food Recognition state
    @Published public var isMultiFoodMode: Bool = true
    @Published public var detectedRegions: [DetectedFoodRegion] = []
    @Published public var selectedRegionId: UUID? = nil
    @Published public var isMultiFoodResult: Bool = false
    @Published public private(set) var multiFoodRecognitionResult: MultiFoodRecognitionResult?
    @Published public var regionBeingEdited: DetectedFoodRegion? = nil
    @Published public private(set) var isSavingMeal: Bool = false

    // Nutrition & Meal adjustments
    @Published public var servingSizeGrams: Double = 400 {
        didSet {
            if let active = activeFoodItem {
                scaledFoodItem = active.scaled(to: servingSizeGrams)
            }
        }
    }
    @Published public private(set) var scaledFoodItem: FoodItem?
    @Published public var selectedMealType: MealType = .lunch
    @Published public var mealNotes: String = ""

    // Manual dish search & correction sheet
    @Published public var isPresentingDishPicker: Bool = false
    @Published public var dishSearchQuery: String = "" {
        didSet {
            searchResults = VietnameseNutritionDatabase.search(query: dishSearchQuery)
        }
    }
    @Published public private(set) var searchResults: [FoodItem] = []

    // Model provenance & engine transparency
    public var isUsingFallbackEngine: Bool {
        if isMultiFoodResult {
            guard let res = multiFoodRecognitionResult else { return false }
            return res.detectionEngine.contains("Fallback") || res.classificationEngine.contains("Fallback")
        } else {
            guard let res = recognitionResult else { return true }
            return res.inferenceEngineName.contains("Fallback") || res.inferenceEngineName.contains("Apple Vision")
        }
    }

    public var activeEngineDescription: String {
        if isMultiFoodResult, let multi = multiFoodRecognitionResult {
            return "\(multi.detectionEngine) + \(multi.classificationEngine)"
        }
        return recognitionResult?.inferenceEngineName ?? "NutriLens SSDLite320 + EfficientNet-B0 (Core ML)"
    }

    public var activeModelVersion: String {
        if isMultiFoodResult {
            return "1.0.0-phase7-detector"
        }
        return recognitionResult?.modelVersion ?? "1.0.0-phase4"
    }

    // Dependencies
    private let recognizeFoodUseCase: RecognizeFoodUseCaseProtocol
    private let recognizeMultiFoodUseCase: RecognizeMultiFoodUseCaseProtocol?
    private let logMealUseCase: LogMealUseCaseProtocol?

    public init(
        recognizeFoodUseCase: RecognizeFoodUseCaseProtocol,
        recognizeMultiFoodUseCase: RecognizeMultiFoodUseCaseProtocol? = nil,
        logMealUseCase: LogMealUseCaseProtocol? = nil
    ) {
        self.recognizeFoodUseCase = recognizeFoodUseCase
        self.recognizeMultiFoodUseCase = recognizeMultiFoodUseCase
        self.logMealUseCase = logMealUseCase
        self.selectedMealType = Self.defaultMealTypeForCurrentTime()
        self.searchResults = VietnameseNutritionDatabase.search(query: "")
    }

    // MARK: - Flow Actions

    public func analyzeImage(data: Data, uiImage: UIImage? = nil) async {
        guard !data.isEmpty else {
            currentStep = .error(.invalidInput("Dữ liệu hình ảnh trống. Vui lòng thử lại."))
            return
        }

        self.capturedImageData = data
        let resolvedImage = uiImage ?? UIImage(data: data)
        self.capturedImage = resolvedImage

        currentStep = .analyzing(stage: "Đang phân tích hình ảnh...")

        do {
            try await Task.sleep(nanoseconds: 120_000_000)

            // Multi-Food pipeline execution
            if isMultiFoodMode, let multiUseCase = recognizeMultiFoodUseCase {
                currentStep = .analyzing(stage: "Phát hiện vùng món bằng SSDLite320 Core ML...")
                let imgW = resolvedImage?.size.width ?? 640
                let imgH = resolvedImage?.size.height ?? 640
                let multiResult = try await multiUseCase.execute(imageData: data, originalImageSize: CGSize(width: imgW, height: imgH))

                if !multiResult.regions.isEmpty {
                    self.multiFoodRecognitionResult = multiResult
                    self.detectedRegions = multiResult.regions
                    self.selectedRegionId = multiResult.regions.first?.id
                    self.isMultiFoodResult = true

                    if let firstRegion = multiResult.regions.first {
                        self.activeFoodItem = firstRegion.primaryCandidate
                        self.servingSizeGrams = firstRegion.servingSizeGrams
                        self.scaledFoodItem = firstRegion.scaledNutrition
                        self.alternativeCandidates = firstRegion.alternativeCandidates.map { DetectedFoodCandidate(item: $0) }
                    }

                    if multiResult.regions.contains(where: { $0.isLowConfidenceWarning }) {
                        AppNotificationStore.shared.post(
                            category: .aiWarning,
                            title: "AI phát hiện món độ tự tin thấp",
                            body: "Có món ăn ngoài 30 món quen thuộc hoặc ánh sáng yếu. Bạn có thể chạm vào món để chọn lại hoặc bật Hybrid Cloud AI trong Cài đặt."
                        )
                    }

                    currentStep = .analyzing(stage: "Hoàn tất nhận diện \(multiResult.regions.count) món ăn...")
                    try await Task.sleep(nanoseconds: 100_000_000)
                    self.currentStep = .recognitionResult
                    return
                }
            }

            // Single-Food fallback or single-food mode
            currentStep = .analyzing(stage: "Nhận diện món ăn bằng Core ML...")
            self.isMultiFoodResult = false
            self.detectedRegions = []
            let result = try await recognizeFoodUseCase.execute(imageData: data)
            self.recognitionResult = result

            guard let primary = result.primaryFood else {
                AppNotificationStore.shared.post(
                    category: .aiWarning,
                    title: "Không nhận diện được món ăn",
                    body: "Ảnh vừa quét nằm ngoài phạm vi nhận diện. Hãy chụp gần và đủ sáng hơn hoặc thêm món thủ công."
                )
                throw AppError.outOfDistribution
            }

            self.activeFoodItem = primary
            self.servingSizeGrams = primary.servingSizeGrams
            self.scaledFoodItem = primary.scaled(to: primary.servingSizeGrams)
            self.alternativeCandidates = result.candidates.filter { $0.item.name != primary.name }

            currentStep = .analyzing(stage: "Hoàn tất tra cứu dinh dưỡng...")
            try await Task.sleep(nanoseconds: 100_000_000)
            self.currentStep = .recognitionResult

        } catch let err as AppError {
            self.currentStep = .error(err)
        } catch {
            self.currentStep = .error(.unknown(error.localizedDescription))
        }
    }

    /// Runs REAL Core ML inference (FoodDetector v2 + SAHI + FoodClassifier) on the dish's real bundled photo.
    public func selectSampleDish(_ item: FoodItem, sampleImage: UIImage? = nil) async {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        let lower = item.vietnameseName.lowercased()
        let assetName: String = {
            if lower.contains("phở") || lower.contains("pho") { return "pho_photo" }
            if lower.contains("cơm tấm") || lower.contains("com tam") { return "com_tam_photo" }
            if lower.contains("bánh mì") || lower.contains("banh mi") { return "banh_mi_photo" }
            if lower.contains("bún chả") || lower.contains("bún thịt nướng") { return "bun_cha_photo" }
            return "banner_salad"
        }()
        let realImage = sampleImage ?? UIImage(named: assetName) ?? UIImage(named: "pho_photo")
        if let realImage, let jpegData = realImage.jpegData(compressionQuality: 0.90) {
            await analyzeImage(data: jpegData, uiImage: realImage)
            return
        }
        #endif
    }

    /// Switch active dish to one of the alternative candidates
    public func selectAlternativeCandidate(_ candidate: DetectedFoodCandidate) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif

        guard let currentPrimary = activeFoodItem else { return }

        let previous = currentPrimary
        self.activeFoodItem = candidate.item
        self.servingSizeGrams = candidate.item.servingSizeGrams
        self.scaledFoodItem = candidate.item.scaled(to: candidate.item.servingSizeGrams)

        var updatedAlternatives = alternativeCandidates.filter { $0.item.name != candidate.item.name }
        updatedAlternatives.insert(DetectedFoodCandidate(item: previous), at: 0)
        self.alternativeCandidates = updatedAlternatives
    }

    /// Update dish to a manually selected dish from search
    public func selectCustomDish(_ item: FoodItem) {
        if isMultiFoodResult {
            let targetId = regionBeingEdited?.id ?? selectedRegionId
            if let targetId, let idx = detectedRegions.firstIndex(where: { $0.id == targetId }) {
                let previousRegion = detectedRegions[idx]
                detectedRegions[idx] = previousRegion.withPrimaryCandidate(item)
                selectedRegionId = detectedRegions[idx].id
                activeFoodItem = detectedRegions[idx].primaryCandidate
                servingSizeGrams = detectedRegions[idx].servingSizeGrams
                scaledFoodItem = detectedRegions[idx].scaledNutrition

                // Active Learning (V2.0): submit dish correction feedback to FastAPI backend
                Task {
                    await NutriLensAPIClient.shared.submitAIFeedback(
                        predictedSlug: previousRegion.primaryCandidate.vietnameseName,
                        correctedSlug: item.vietnameseName,
                        detectorConfidence: previousRegion.detectionConfidence,
                        classifierConfidence: previousRegion.classificationConfidence
                    )
                }
            }
            regionBeingEdited = nil
        } else {
            self.activeFoodItem = item
            self.servingSizeGrams = item.servingSizeGrams
            self.scaledFoodItem = item.scaled(to: item.servingSizeGrams)
        }
        self.isPresentingDishPicker = false
    }

    // MARK: - Multi-Food Operations

    public func deleteRegion(id: UUID) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        detectedRegions.removeAll { $0.id == id }
        if selectedRegionId == id {
            selectedRegionId = detectedRegions.first?.id
        }
        if let first = detectedRegions.first {
            activeFoodItem = first.primaryCandidate
            servingSizeGrams = first.servingSizeGrams
            scaledFoodItem = first.scaledNutrition
        } else {
            activeFoodItem = nil
            scaledFoodItem = nil
        }
    }

    public func addManualRegion(box: BoundingBox) {
        guard let image = capturedImage else { return }
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif

        Task {
            if let multiUseCase = recognizeMultiFoodUseCase {
                do {
                    let newRegion = try await multiUseCase.classifyRegion(from: image, normalizedBox: box)
                    self.detectedRegions.append(newRegion)
                    self.selectedRegionId = newRegion.id
                    self.isMultiFoodResult = true
                    if newRegion.isLowConfidenceWarning {
                        self.regionBeingEdited = newRegion
                        self.isPresentingDishPicker = true
                    }
                    return
                } catch {}
            }
            let unverifiedDish = VietnameseNutritionDatabase.findBestMatch(for: "pho", confidence: 0.50)
            let region = DetectedFoodRegion(
                boundingBox: box,
                primaryCandidate: unverifiedDish,
                confidence: 0.50,
                detectionConfidence: 0.50,
                classificationConfidence: 0.50,
                isLowConfidenceWarning: true,
                verificationStatus: .manuallyAdded
            )
            self.detectedRegions.append(region)
            self.selectedRegionId = region.id
            self.isMultiFoodResult = true
            self.regionBeingEdited = region
            self.isPresentingDishPicker = true
        }
    }

    public func selectRegion(id: UUID) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.selectedRegionId = id
        if let reg = detectedRegions.first(where: { $0.id == id }) {
            self.activeFoodItem = reg.primaryCandidate
            self.servingSizeGrams = reg.servingSizeGrams
            self.scaledFoodItem = reg.scaledNutrition
        }
    }

    public func proceedToNutritionReview() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.currentStep = .nutritionReview
    }

    public func returnToRecognitionResult() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.currentStep = .recognitionResult
    }

    public func adjustServing(delta: Double) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        let updated = max(50, servingSizeGrams + delta)
        self.servingSizeGrams = updated
    }

    public func setServingGrams(_ grams: Double) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.servingSizeGrams = max(50, grams)
    }

    public func setMealType(_ type: MealType) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.selectedMealType = type
    }

    public func confirmAndSave() async throws -> MealRecord {
        if isMultiFoodResult && !detectedRegions.isEmpty {
            return try await confirmAndSaveMultiFood()
        }

        guard !isSavingMeal else {
            throw AppError.invalidInput("Bữa ăn đang được xử lý lưu.")
        }

        guard let finalItem = scaledFoodItem ?? activeFoodItem else {
            throw AppError.invalidInput("Không có thông tin món ăn hợp lệ để lưu.")
        }

        isSavingMeal = true
        defer { isSavingMeal = false }

        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif

        self.currentStep = .saving

        let record = MealRecord(
            mealType: selectedMealType,
            items: [finalItem],
            notes: mealNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : mealNotes
        )

        if let logMealUseCase {
            try await logMealUseCase.execute(meal: record)
        }

        self.currentStep = .saveSuccess(record)
        return record
    }

    public func confirmAndSaveMultiFood() async throws -> MealRecord {
        guard !isSavingMeal else {
            throw AppError.invalidInput("Bữa ăn đang được xử lý lưu.")
        }

        guard !detectedRegions.isEmpty else {
            throw AppError.invalidInput("Không có món ăn nào trong bữa ăn.")
        }

        isSavingMeal = true
        defer { isSavingMeal = false }

        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif

        self.currentStep = .saving

        let items = detectedRegions.map(\.scaledNutrition)
        let record = MealRecord(
            mealType: selectedMealType,
            items: items,
            notes: mealNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : mealNotes
        )

        if let logMealUseCase {
            try await logMealUseCase.execute(meal: record)
        }

        self.currentStep = .saveSuccess(record)
        return record
    }

    public func retake() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        reset()
    }

    public func reset() {
        currentStep = .camera
        capturedImage = nil
        capturedImageData = nil
        recognitionResult = nil
        multiFoodRecognitionResult = nil
        detectedRegions = []
        selectedRegionId = nil
        isMultiFoodResult = false
        regionBeingEdited = nil
        activeFoodItem = nil
        scaledFoodItem = nil
        alternativeCandidates = []
        servingSizeGrams = 400
        mealNotes = ""
        isPresentingDishPicker = false
        selectedMealType = Self.defaultMealTypeForCurrentTime()
    }

    // MARK: - Helpers

    public static func defaultMealTypeForCurrentTime() -> MealType {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<11:
            return .breakfast
        case 11..<15:
            return .lunch
        case 15..<18:
            return .snack
        case 18..<23:
            return .dinner
        default:
            return .snack
        }
    }
}
