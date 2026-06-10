import AVFAudio
import Foundation
import Speech

@available(macOS 26.0, *)
public struct TranscriptResult: Sendable, Equatable {
    public let text: String
    public let locale: Locale

    public init(text: String, locale: Locale) {
        self.text = text
        self.locale = locale
    }
}

@available(macOS 26.0, *)
public struct Transcriber: Sendable {
    private let languageDetector: LanguageDetector

    public init(languageDetector: LanguageDetector = LanguageDetector()) {
        self.languageDetector = languageDetector
    }

    public func transcribe(
        fileURL: URL,
        localeOverride: Locale? = nil,
        progress: ProgressHandler? = nil
    ) async throws -> TranscriptResult {
        progress?(.init(stage: .preparing, message: "Preparing \(fileURL.lastPathComponent)...", fractionCompleted: nil))

        let locale: Locale
        if let localeOverride {
            locale = try await AssetManager.ensureAssets(for: localeOverride, progress: progress)
        } else {
            locale = try await languageDetector.resolveLocale(for: fileURL, progress: progress).locale
        }
        try Task.checkCancellation()

        progress?(.init(stage: .transcribing, message: "Transcribing \(fileURL.lastPathComponent)...", fractionCompleted: nil))
        let text = try await transcribeWithAudioFile(fileURL: fileURL, locale: locale, progress: progress)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            throw ScribeError.emptyTranscript
        }

        return TranscriptResult(text: text, locale: locale)
    }

    private func transcribeWithAudioFile(fileURL: URL, locale: Locale, progress: ProgressHandler?) async throws -> String {
        let audioFile: AVAudioFile
        do {
            audioFile = try AVAudioFile(forReading: fileURL)
        } catch {
            throw ScribeError.unsupportedAudio(fileURL)
        }

        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: []
        )
        let analyzer = SpeechAnalyzer(modules: [transcriber])

        try await analyzer.prepareToAnalyze(in: audioFile.processingFormat) { analysisProgress in
            progress?(.init(
                stage: .preparing,
                message: "Preparing speech analysis...",
                fractionCompleted: analysisProgress.fractionCompleted.isFinite ? analysisProgress.fractionCompleted : nil
            ))
        }

        return try await withTaskCancellationHandler {
            try await analyzer.start(inputAudioFile: audioFile, finishAfterFile: true)

            var pieces: [String] = []
            for try await result in transcriber.results {
                guard result.isFinal else {
                    continue
                }
                pieces.append(String(result.text.characters))
            }
            // A cancelled analyzer ends the results stream without throwing; surface the cancellation.
            try Task.checkCancellation()

            return pieces.joined(separator: "\n")
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }
}
