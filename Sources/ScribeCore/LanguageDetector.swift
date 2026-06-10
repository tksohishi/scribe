import AVFAudio
import CoreMedia
import Foundation
import NaturalLanguage
import Speech

@available(macOS 26.0, *)
public struct LanguageDetector: Sendable {
    public struct Decision: Sendable, Equatable {
        public let locale: Locale
        public let speechConfidence: Double
        public let naturalLanguage: NLLanguage?
    }

    private let previewSeconds: Double

    public init(previewSeconds: Double = 25) {
        self.previewSeconds = previewSeconds
    }

    /// The user's preferred languages, mapped to supported speech locales and deduplicated.
    /// Falls back to en-US when none of them is supported.
    public static func candidateLocales() async -> [Locale] {
        var seen = Set<String>()
        var candidates: [Locale] = []
        for identifier in Locale.preferredLanguages {
            guard let supported = try? await AssetManager.supportedLocale(for: Locale(identifier: identifier)) else {
                continue
            }
            if seen.insert(supported.identifier).inserted {
                candidates.append(supported)
            }
        }
        if candidates.isEmpty, let fallback = try? await AssetManager.supportedLocale(for: Locale(identifier: "en-US")) {
            candidates.append(fallback)
        }
        return candidates
    }

    public func resolveLocale(for fileURL: URL, progress: ProgressHandler? = nil) async throws -> Decision {
        let candidates = await Self.candidateLocales()
        guard !candidates.isEmpty else {
            throw ScribeError.speechUnavailable
        }

        // One viable language: nothing to detect, and no reason to download other models.
        if candidates.count == 1 {
            let locale = try await AssetManager.ensureAssets(for: candidates[0], progress: progress)
            progress?(.init(stage: .detectingLanguage, message: "Using \(locale.identifier) (only supported preferred language).", fractionCompleted: nil))
            return Decision(locale: locale, speechConfidence: 1, naturalLanguage: nil)
        }

        progress?(.init(stage: .detectingLanguage, message: "Detecting language...", fractionCompleted: nil))

        var previews: [Decision] = []
        var lastError: Error?
        for supported in candidates {
            try Task.checkCancellation()
            do {
                _ = try await AssetManager.ensureAssets(for: supported, progress: progress)
                previews.append(try await preview(fileURL: fileURL, locale: supported))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                // One candidate failing (e.g. its assets can't download offline) must not
                // abort detection while another candidate already produced a preview.
                lastError = error
            }
        }

        guard let best = previews.max(by: { $0.speechConfidence < $1.speechConfidence }) else {
            throw lastError ?? ScribeError.speechUnavailable
        }

        let expectedLanguage = NLLanguage(rawValue: best.locale.language.languageCode?.identifier ?? "")
        if let language = best.naturalLanguage, language != expectedLanguage {
            progress?(.init(
                stage: .detectingLanguage,
                message: "NaturalLanguage disagreed with the selected speech locale; keeping \(best.locale.identifier) by speech confidence.",
                fractionCompleted: nil
            ))
        }

        return best
    }

    private func preview(fileURL: URL, locale: Locale) async throws -> Decision {
        let audioFile: AVAudioFile
        do {
            audioFile = try AVAudioFile(forReading: fileURL)
        } catch {
            throw ScribeError.unsupportedAudio(fileURL)
        }

        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [.fastResults],
            attributeOptions: [.transcriptionConfidence]
        )
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let fileDuration = Double(audioFile.length) / audioFile.processingFormat.sampleRate

        try await analyzer.prepareToAnalyze(in: audioFile.processingFormat)

        var transcript = ""
        var confidenceValues: [Double] = []

        try await withTaskCancellationHandler {
            if fileDuration <= previewSeconds {
                // Shorter than the preview window: finalizing "through" a cutoff past the last
                // sample would wait forever, so let end-of-file finish the analysis instead.
                try await analyzer.start(inputAudioFile: audioFile, finishAfterFile: true)
            } else {
                let cutoff = CMTime(seconds: previewSeconds, preferredTimescale: 600)
                try await analyzer.start(inputAudioFile: audioFile, finishAfterFile: false)
                try await analyzer.finalizeAndFinish(through: cutoff)
            }

            for try await result in transcriber.results {
                guard result.isFinal else {
                    continue
                }
                transcript += String(result.text.characters)
                confidenceValues.append(contentsOf: Self.confidenceValues(in: result.text))
            }
            try Task.checkCancellation()
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }

        let confidence: Double
        if confidenceValues.isEmpty {
            confidence = transcript.isEmpty ? 0 : 0.5
        } else {
            confidence = confidenceValues.reduce(0, +) / Double(confidenceValues.count)
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(transcript)

        return Decision(
            locale: locale,
            speechConfidence: confidence,
            naturalLanguage: recognizer.dominantLanguage
        )
    }

    private static func confidenceValues(in attributedString: AttributedString) -> [Double] {
        attributedString.runs.compactMap { run in
            run[AttributeScopes.SpeechAttributes.ConfidenceAttribute.self]
        }
    }
}
