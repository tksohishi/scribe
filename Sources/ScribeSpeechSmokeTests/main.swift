import Foundation
import ScribeCore

enum SpeechSmokeError: Error, CustomStringConvertible {
    case missingArguments
    case missingFile(String)
    case emptyTranscript(String)

    var description: String {
        switch self {
        case .missingArguments:
            "usage: ScribeSpeechSmokeTests <audio-file> [audio-file ...]"
        case .missingFile(let path):
            "missing audio file: \(path)"
        case .emptyTranscript(let path):
            "empty transcript for: \(path)"
        }
    }
}

@available(macOS 26.0, *)
@main
struct ScribeSpeechSmokeTests {
    static func main() async throws {
        var paths = Array(CommandLine.arguments.dropFirst())
        let detect = paths.first == "--detect"
        if detect {
            paths.removeFirst()
        }
        guard !paths.isEmpty else {
            throw SpeechSmokeError.missingArguments
        }

        for path in paths {
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw SpeechSmokeError.missingFile(path)
            }

            let locale: Locale? = detect ? nil : localeOverride(for: url)
            stderr("Transcribing \(url.lastPathComponent) with \(locale?.identifier ?? "auto-detect")")

            let result = try await Transcriber().transcribe(fileURL: url, localeOverride: locale) { update in
                stderr(update.message)
            }

            guard !result.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SpeechSmokeError.emptyTranscript(path)
            }

            print("ok \(url.lastPathComponent) \(result.locale.identifier) \(result.text.count) chars")
        }
    }

    private static func localeOverride(for url: URL) -> Locale {
        let name = url.deletingPathExtension().lastPathComponent.lowercased()
        if name.contains("ja") {
            return Locale(identifier: "ja-JP")
        }
        return Locale(identifier: "en-US")
    }

    private static func stderr(_ message: String) {
        guard let data = "\(message)\n".data(using: .utf8) else {
            return
        }
        FileHandle.standardError.write(data)
    }
}
