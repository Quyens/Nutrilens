//
//  FoodRecognitionViewModel.swift
//  NutriLens
//
//  Created for NutriLens Clean Architecture iOS App.
//  Coordinates the end-to-end AI Food Recognition flow:
//  Camera/Picker -> AI Inference -> Multi-Food Region Localizations -> Result Review -> Nutrition Confirmation -> SwiftData Persistence.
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

    // Phase 07: Multi-Food Recognition & Bounding Box Overlays
    @Published public var detectedRegions: [DetectedFoodRegion] = []
    @Published public var selectedRegionId: UUID? = nil
    @Published public var isMultiFoodMode: Bool = true
    @Published public private(set) var multiFoodResult: MultiFoodRecognitionResult? = nil
    @Published public var isPresentingManualCrop: Bool = false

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
        guard let res = recognitionResult else { return true }
        return res.inferenceEngineName.contains("Fallback") || res.inferenceEngineName.contains("Apple Vision")
    }

    public var activeEngineDescription: String {
        if isMultiFoodMode, let multi = multiFoodResult {
            return "\(multi.detectionEngine) + \(multi.classificationEngine)"
        }
        return recognitionResult?.inferenceEngineName ?? "Apple Vision Fallback (Experimental)"
    }

    public var activeModelVersion: String {
        recognitionResult?.modelVersion ?? "Pending Core ML Integration"
    }

    // Dependencies
    private let recognizeFoodUseCase: RecognizeFoodUseCaseProtocol
    private let recognizeMultiFoodUseCase: RecognizeMultiFoodUseCaseProtocol
    private let logMealUseCase: LogMealUseCaseProtocol?

    public init(
        recognizeFoodUseCase: RecognizeFoodUseCaseProtocol,
        recognizeMultiFoodUseCase: RecognizeMultiFoodUseCaseProtocol? = nil,
        logMealUseCase: LogMealUseCaseProtocol? = nil
    ) {
        self.recognizeFoodUseCase = recognizeFoodUseCase
        self.recognizeMultiFoodUseCase = recognizeMultiFoodUseCase ?? RecognizeMultiFoodUseCase(repository: MultiFoodRecognitionRepository())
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
        let img = uiImage ?? UIImage(data: data)
        self.capturedImage = img

        // Stage 1: Preprocessing & Neural Inference
        currentStep = .analyzing(stage: "Đang phân tích hình ảnh...")

        do {
            try await Task.sleep(nanoseconds: 200_000_000) // Brief smooth transition for UX
            currentStep = .analyzing(stage: "Nhận diện đa món ăn bằng Vision Saliency & Core ML...")

            // Single food baseline
            let result = try await recognizeFoodUseCase.execute(imageData: data)
            self.recognitionResult = result

            guard let primary = result.primaryFood else {
                throw AppError.outOfDistribution
            }

            self.activeFoodItem = primary
            self.servingSizeGrams = primary.servingSizeGrams
            self.scaledFoodItem = primary.scaled(to: primary.servingSizeGrams)
            self.alternativeCandidates = result.candidates.filter { $0.item.name != primary.name }

            // Phase 07: Multi-food detection pipeline
            let imageSize = img?.size ?? CGSize(width: 800, height: 600)
            if let multiResult = try? await recognizeMultiFoodUseCase.execute(imageData: data, originalImageSize: imageSize),
               !multiResult.regions.isEmpty {
                self.multiFoodResult = multiResult
                self.detectedRegions = multiResult.regions
                self.selectedRegionId = multiResult.regions.first?.id
                if multiResult.regions.count > 1 {
                    self.isMultiFoodMode = true
                }
            } else {
                // Construct single region as fallback
                let singleRegion = DetectedFoodRegion(
                    boundingBox: BoundingBox(x: 0.10, y: 0.10, width: 0.80, height: 0.80),
                    primaryCandidate: primary,
                    alternativeCandidates: alternativeCandidates.map { $0.item },
                    confidence: primary.confidence,
                    verificationStatus: .predicted,
                    servingSizeGrams: primary.servingSizeGrams
                )
                self.detectedRegions = [singleRegion]
                self.selectedRegionId = singleRegion.id
            }

            currentStep = .analyzing(stage: "Hoàn tất tra cứu dinh dưỡng...")
            try await Task.sleep(nanoseconds: 150_000_000)

            self.currentStep = .recognitionResult

        } catch let err as AppError {
            self.currentStep = .error(err)
        } catch {
            self.currentStep = .error(.unknown(error.localizedDescription))
        }
    }

    /// Select one of the quick Vietnamese sample dishes (great for simulator testing)
    public func selectSampleDish(_ item: FoodItem, sampleImage: UIImage? = nil) async {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif

        let payload = Data("sample_\(item.vietnameseName)".utf8)
        self.capturedImageData = payload
        self.capturedImage = sampleImage ?? UIImage(named: "banner_salad")

        currentStep = .analyzing(stage: "Mô phỏng quét món: \(item.vietnameseName)...")
        try? await Task.sleep(nanoseconds: 300_000_000)

        self.activeFoodItem = item
        self.servingSizeGrams = item.servingSizeGrams
        self.scaledFoodItem = item.scaled(to: item.servingSizeGrams)

        // Realistic alternative dishes
        let others = VietnameseNutritionDatabase.dishes
            .filter { $0.vietnameseName != item.vietnameseName }
            .prefix(2)
            .map { DetectedFoodCandidate(item: $0.toFoodItem(confidence: 0.28)) }

        self.alternativeCandidates = Array(others)
        self.recognitionResult = RecognitionResult(
            candidates: [DetectedFoodCandidate(item: item)] + others,
            isOutOfDistribution: false,
            inferenceDurationSeconds: 0.045,
            modelVersion: "Sample Simulator Preset",
            inferenceEngineName: "Apple Vision + Core ML Preset"
        )

        // Setup 3 authentic multi-food regions for rich demo & simulator testing
        let dish1 = item
        let dish2 = VietnameseNutritionDatabase.findBestMatch(for: "goi_cuon", confidence: 0.88)
        let dish3 = VietnameseNutritionDatabase.findBestMatch(for: "cha_gio", confidence: 0.82)

        let region1 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.05, y: 0.08, width: 0.55, height: 0.50),
            primaryCandidate: dish1,
            alternativeCandidates: [VietnameseNutritionDatabase.findBestMatch(for: "bun_bo_hue", confidence: 0.35)],
            confidence: 0.94,
            verificationStatus: .predicted,
            servingSizeGrams: dish1.servingSizeGrams
        )

        let region2 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.62, y: 0.12, width: 0.34, height: 0.38),
            primaryCandidate: dish2,
            alternativeCandidates: [VietnameseNutritionDatabase.findBestMatch(for: "nem_ran", confidence: 0.40)],
            confidence: 0.88,
            verificationStatus: .predicted,
            servingSizeGrams: dish2.servingSizeGrams
        )

        let region3 = DetectedFoodRegion(
            boundingBox: BoundingBox(x: 0.20, y: 0.60, width: 0.60, height: 0.34),
            primaryCandidate: dish3,
            alternativeCandidates: [VietnameseNutritionDatabase.findBestMatch(for: "banh_xeo", confidence: 0.30)],
            confidence: 0.82,
            verificationStatus: .predicted,
            servingSizeGrams: dish3.servingSizeGrams
        )

        self.detectedRegions = [region1, region2, region3]
        self.selectedRegionId = region1.id
        self.isMultiFoodMode = true
        self.multiFoodResult = MultiFoodRecognitionResult(
            regions: [region1, region2, region3],
            originalImageSize: CGSize(width: 800, height: 600),
            inferenceDurationSeconds: 0.045,
            detectionEngine: "Apple Vision Objectness Saliency + NMS",
            classificationEngine: "NutriLens EfficientNet-B0 (Float16)"
        )

        self.currentStep = .recognitionResult
    }

    // MARK: - Multi-Food Region Management

    public func selectRegion(id: UUID) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.selectedRegionId = id
        if let matched = detectedRegions.first(where: { $0.id == id }) {
            self.activeFoodItem = matched.primaryCandidate
            self.servingSizeGrams = matched.servingSizeGrams
            self.scaledFoodItem = matched.scaledNutrition
        }
    }

    public func removeRegion(id: UUID) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        detectedRegions.removeAll { $0.id == id }
        if selectedRegionId == id {
            selectedRegionId = detectedRegions.first?.id
            if let first = detectedRegions.first {
                self.activeFoodItem = first.primaryCandidate
                self.servingSizeGrams = first.servingSizeGrams
                self.scaledFoodItem = first.scaledNutrition
            }
        }
    }

    public func updateRegionPortion(id: UUID, grams: Double) {
        guard let index = detectedRegions.firstIndex(where: { $0.id == id }) else { return }
        detectedRegions[index] = detectedRegions[index].withServingGrams(grams)
        if selectedRegionId == id {
            self.servingSizeGrams = grams
            self.scaledFoodItem = detectedRegions[index].scaledNutrition
        }
    }

    public func swapRegionCandidate(id: UUID, newCandidate: FoodItem) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        guard let index = detectedRegions.firstIndex(where: { $0.id == id }) else { return }
        detectedRegions[index] = detectedRegions[index].withPrimaryCandidate(newCandidate)
        if selectedRegionId == id {
            self.activeFoodItem = newCandidate
            self.servingSizeGrams = newCandidate.servingSizeGrams
            self.scaledFoodItem = detectedRegions[index].scaledNutrition
        }
    }

    public func addManualRegion(box: BoundingBox, dish: FoodItem? = nil) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        let defaultDish = dish ?? VietnameseNutritionDatabase.findBestMatch(for: "banh_mi", confidence: 0.90)
        let newRegion = DetectedFoodRegion(
            boundingBox: box,
            primaryCandidate: defaultDish,
            alternativeCandidates: [],
            confidence: 0.90,
            verificationStatus: .manuallyAdded,
            servingSizeGrams: defaultDish.servingSizeGrams
        )
        detectedRegions.append(newRegion)
        selectedRegionId = newRegion.id
    }

    public func toggleMultiFoodMode() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        isMultiFoodMode.toggle()
    }

    // MARK: - Staging & Saving Actions

    public func stageAllConfirmedRegions(into logMealViewModel: LogMealViewModel) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif
        let itemsToStage = detectedRegions.map {
            (food: $0.primaryCandidate, grams: $0.servingSizeGrams)
        }
        logMealViewModel.stageMultipleFoods(itemsToStage)
    }

    public func saveMultiFoodDirectly() async throws -> MealRecord {
        guard !detectedRegions.isEmpty else {
            throw AppError.invalidInput("Không có món ăn nào được chọn để lưu.")
        }

        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif

        self.currentStep = .saving

        let items: [FoodItem] = detectedRegions.map { $0.scaledNutrition }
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

    /// Switch active dish to one of the alternative candidates
    public func selectAlternativeCandidate(_ candidate: DetectedFoodCandidate) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif

        guard let currentPrimary = activeFoodItem else { return }

        // Swap primary and candidate
        let previous = currentPrimary
        self.activeFoodItem = candidate.item
        self.servingSizeGrams = candidate.item.servingSizeGrams
        self.scaledFoodItem = candidate.item.scaled(to: candidate.item.servingSizeGrams)

        var updatedAlternatives = alternativeCandidates.filter { $0.item.name != candidate.item.name }
        updatedAlternatives.insert(DetectedFoodCandidate(item: previous), at: 0)
        self.alternativeCandidates = updatedAlternatives

        // Also update selected region if in multi-food mode
        if let selId = selectedRegionId {
            swapRegionCandidate(id: selId, newCandidate: candidate.item)
        }
    }

    /// Update dish to a manually selected dish from search
    public func selectCustomDish(_ item: FoodItem) {
        self.activeFoodItem = item
        self.servingSizeGrams = item.servingSizeGrams
        self.scaledFoodItem = item.scaled(to: item.servingSizeGrams)
        self.isPresentingDishPicker = false

        if let selId = selectedRegionId {
            swapRegionCandidate(id: selId, newCandidate: item)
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
        if let selId = selectedRegionId {
            updateRegionPortion(id: selId, grams: updated)
        }
    }

    public func setServingGrams(_ grams: Double) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        let updated = max(50, grams)
        self.servingSizeGrams = updated
        if let selId = selectedRegionId {
            updateRegionPortion(id: selId, grams: updated)
        }
    }

    public func setMealType(_ type: MealType) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        self.selectedMealType = type
    }

    public func confirmAndSave() async throws -> MealRecord {
        if currentStep != .nutritionReview && isMultiFoodMode && detectedRegions.count > 1 {
            return try await saveMultiFoodDirectly()
        }

        guard let finalItem = scaledFoodItem ?? activeFoodItem else {
            throw AppError.invalidInput("Không có thông tin món ăn hợp lệ để lưu.")
        }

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
        multiFoodResult = nil
        detectedRegions = []
        selectedRegionId = nil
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
