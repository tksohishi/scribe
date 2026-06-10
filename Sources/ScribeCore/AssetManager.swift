import Foundation
import Speech

@available(macOS 26.0, *)
public enum AssetManager {
    public static func supportedLocale(for locale: Locale) async throws -> Locale {
        guard SpeechTranscriber.isAvailable else {
            throw ScribeError.speechUnavailable
        }

        guard let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
            throw ScribeError.unsupportedLocale(locale.identifier)
        }

        return supported
    }

    public static func ensureAssets(for locale: Locale, progress: ProgressHandler? = nil) async throws -> Locale {
        let supported = try await supportedLocale(for: locale)
        _ = try await AssetInventory.reserve(locale: supported)

        let transcriber = SpeechTranscriber(locale: supported, preset: .transcription)
        let modules: [any SpeechModule] = [transcriber]
        let status = await AssetInventory.status(forModules: modules)

        switch status {
        case .installed:
            progress?(.init(stage: .installingAssets, message: "Speech assets are installed.", fractionCompleted: 1))
            return supported
        case .unsupported:
            throw ScribeError.assetUnavailable(supported.identifier)
        case .supported, .downloading:
            progress?(.init(stage: .installingAssets, message: "Installing speech assets for \(supported.identifier)...", fractionCompleted: nil))
            guard let request = try await AssetInventory.assetInstallationRequest(supporting: modules) else {
                return supported
            }
            try await request.downloadAndInstall()
            progress?(.init(stage: .installingAssets, message: "Speech assets are installed.", fractionCompleted: 1))
            return supported
        @unknown default:
            throw ScribeError.assetUnavailable(supported.identifier)
        }
    }
}
