import Foundation

public enum ScribeError: Error, Equatable, LocalizedError {
    case speechUnavailable
    case unsupportedLocale(String)
    case unsupportedAudio(URL)
    case assetUnavailable(String)
    case emptyTranscript
    case outputWriteFailed(URL, String)

    public var errorDescription: String? {
        switch self {
        case .speechUnavailable:
            "Speech transcription is not available on this Mac."
        case .unsupportedLocale(let identifier):
            "Speech transcription does not support \(identifier) on this Mac."
        case .unsupportedAudio(let url):
            "Scribe cannot read \(url.lastPathComponent) as an audio file."
        case .assetUnavailable(let identifier):
            "Speech assets for \(identifier) are not available."
        case .emptyTranscript:
            "No transcript text was produced for this file."
        case .outputWriteFailed(let url, let reason):
            "Could not write \(url.lastPathComponent): \(reason)"
        }
    }
}
