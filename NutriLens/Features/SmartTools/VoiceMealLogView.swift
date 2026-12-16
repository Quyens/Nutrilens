//
//  VoiceMealLogView.swift
//  NutriLens
//
//  V3.0: Real-Time Vietnamese Voice Meal Logging using Apple Speech (vi-VN) + AVAudioEngine
//  -> Multi-Dish NLP Parsing -> 1-Tap Diary Logging.
//

import AVFoundation
import Speech
import SwiftUI

@MainActor
public final class VietnameseVoiceRecorder: ObservableObject {
    @Published public var transcript: String = ""
    @Published public var isRecording: Bool = false
    @Published public var errorMessage: String? = nil

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    public init() {}

    public func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            Task { await requestPermissionsAndStart() }
        }
    }

    private func requestPermissionsAndStart() async {
        errorMessage = nil

        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            errorMessage = "Vui lòng cấp quyền Nhận dạng giọng nói (Speech Recognition) trong Cài đặt iPhone."
            return
        }

        let micGranted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard micGranted else {
            errorMessage = "Vui lòng cấp quyền Micro trong Cài đặt iPhone để đọc tên bữa ăn."
            return
        }

        startRecording()
    }

    private func startRecording() {
        stopRecording()

        guard let speechRecognizer, speechRecognizer.isAvailable else {
            errorMessage = "Bộ nhận dạng giọng nói tiếng Việt tạm thời chưa sẵn sàng trên thiết bị này."
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        self.stopRecording()
                    }
                }
            }
        } catch {
            errorMessage = "Không thể khởi động micro: \(error.localizedDescription)"
            stopRecording()
        }
    }

    public func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
    }
}

public struct VoiceMealLogView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recorder = VietnameseVoiceRecorder()

    public var onLogItems: (([CloudNutritionEstimate]) -> Void)?

    @State private var parsedItems: [CloudNutritionEstimate] = []
    @State private var isParsing: Bool = false
    @State private var hasParsed: Bool = false

    private let brandGradient = LinearGradient(
        colors: [Color(red: 0.22, green: 0.72, blue: 0.44), Color(red: 0.10, green: 0.58, blue: 0.34)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init(onLogItems: (([CloudNutritionEstimate]) -> Void)? = nil) {
        self.onLogItems = onLogItems
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(brandGradient).frame(width: 38, height: 38)
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ghi Món Bằng Giọng Nói")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text("Apple Speech vi-VN · Tự tách đa món & tính Calo")
                        .font(.system(size: 11.5))
                        .foregroundColor(AppColors.textSecondary)
                }
                Spacer()
                Button {
                    recorder.stopRecording()
                    dismiss()
                } label: {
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

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Mic Card
                    VStack(spacing: 14) {
                        Button {
                            #if canImport(UIKit)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            #endif
                            recorder.toggleRecording()
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(recorder.isRecording ? Color.red.opacity(0.16) : Color(red: 0.16, green: 0.68, blue: 0.38).opacity(0.14))
                                    .frame(width: 114, height: 114)
                                    .scaleEffect(recorder.isRecording ? 1.12 : 1.0)
                                    .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: recorder.isRecording)

                                Circle()
                                    .fill(recorder.isRecording ? AnyShapeStyle(Color.red) : AnyShapeStyle(brandGradient))
                                    .frame(width: 84, height: 84)
                                    .shadow(color: (recorder.isRecording ? Color.red : Color(red: 0.10, green: 0.58, blue: 0.34)).opacity(0.32), radius: 10, x: 0, y: 5)

                                Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                        .buttonStyle(.plain)

                        Text(recorder.isRecording ? "Đang nghe tiếng Việt... chạm để dừng" : "Chạm Micro và đọc: \"1 tô phở bò và 1 ly cà phê sữa đá\"")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(recorder.isRecording ? .red : AppColors.textSecondary)
                            .multilineTextAlignment(.center)

                        TextEditor(text: $recorder.transcript)
                            .font(.system(size: 14.5))
                            .frame(height: 80)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .background(Color(red: 0.96, green: 0.985, blue: 0.97))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(red: 0.85, green: 0.92, blue: 0.88), lineWidth: 1))

                        Button {
                            recorder.stopRecording()
                            analyzeTranscript()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                Text(isParsing ? "Đang phân tích bữa ăn..." : "Phân tích Calo & Dinh dưỡng")
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isParsing || recorder.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(18)
                    .background(Color.white.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))

                    if let err = recorder.errorMessage {
                        Text(err)
                            .font(.system(size: 12.5))
                            .foregroundColor(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if hasParsed && parsedItems.isEmpty && !isParsing {
                        Text("Chưa nhận diện được món ăn trong câu vừa đọc. Hãy thử nói rõ tên món như phở bò, cơm tấm, bánh mì, bún bò, gỏi cuốn...")
                            .font(.system(size: 13))
                            .foregroundColor(AppColors.textSecondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if !parsedItems.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Đã tách được \(parsedItems.count) món ăn")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(AppColors.textPrimary)

                            ForEach(parsedItems, id: \.canonicalSlug) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.dishName)
                                            .font(.system(size: 14.5, weight: .bold))
                                            .foregroundColor(AppColors.textPrimary)
                                        Text("Đạm \(Int(item.proteinGrams))g · Carb \(Int(item.carbGrams))g · Béo \(Int(item.fatGrams))g")
                                            .font(.system(size: 12))
                                            .foregroundColor(AppColors.textSecondary)
                                    }
                                    Spacer()
                                    Text("\(Int(item.calories)) kcal")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(Color(red: 0.10, green: 0.58, blue: 0.34))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color(red: 0.90, green: 0.96, blue: 0.92))
                                        .clipShape(Capsule())
                                }
                                .padding(14)
                                .background(Color.white.opacity(0.96))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(red: 0.87, green: 0.93, blue: 0.89), lineWidth: 1))
                            }

                            if let onLogItems {
                                Button {
                                    onLogItems(parsedItems)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "checkmark.circle.fill")
                                        Text("Lưu tất cả vào Nhật ký")
                                    }
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(brandGradient)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                }
                            }
                        }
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
        .onDisappear {
            recorder.stopRecording()
        }
    }

    private func analyzeTranscript() {
        let query = recorder.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        isParsing = true
        hasParsed = true
        Task {
            let items = await NutriLensAPIClient.shared.parseMealText(query)
            await MainActor.run {
                parsedItems = items
                isParsing = false
            }
        }
    }
}
