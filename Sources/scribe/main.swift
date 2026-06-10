import Foundation
import ScribeCore
import Synchronization

let scribeVersion = "0.1.0"

let usageText = """
usage: scribe [--locale <id>] [-o <path>] <audio-file>

Transcribe an audio file on-device with Apple Speech. No length limit.
Reads any CoreAudio format (m4a, wav, mp3, aiff, caf, ...). The transcript
goes to stdout; progress and the chosen locale go to stderr. First use of
a locale downloads its speech model (one-time, offline afterwards).

options:
  --locale <id>        skip auto-detection and use this locale (any Apple
                       Speech locale; auto-detection considers the system's
                       preferred languages)
  -o, --output <path>  write the transcript to <path> instead of stdout
  --version            show version
  -h, --help           show this help

exit status: 0 success, 1 transcription failure, 64 usage error
"""

struct CLIArguments {
    var localeOverride: Locale?
    var outputPath: String?
    var audioPath: String
}

enum CLIError: Error, CustomStringConvertible {
    case usage(String)
    case missingFile(String)

    var description: String {
        switch self {
        case .usage(let message):
            "scribe: \(message)\n\(usageText)"
        case .missingFile(let path):
            "scribe: no such file: \(path)"
        }
    }
}

func parseArguments(_ arguments: [String]) throws -> CLIArguments {
    var localeOverride: Locale?
    var outputPath: String?
    var positionals: [String] = []

    var index = 0
    while index < arguments.count {
        let argument = arguments[index]
        switch argument {
        case "--locale":
            guard index + 1 < arguments.count else {
                throw CLIError.usage("--locale requires a value")
            }
            index += 1
            localeOverride = Locale(identifier: arguments[index])
        case "-o", "--output":
            guard index + 1 < arguments.count else {
                throw CLIError.usage("\(argument) requires a value")
            }
            index += 1
            outputPath = arguments[index]
        default:
            guard !argument.hasPrefix("-") else {
                throw CLIError.usage("unknown option: \(argument)")
            }
            positionals.append(argument)
        }
        index += 1
    }

    guard positionals.count == 1 else {
        throw CLIError.usage(positionals.isEmpty ? "missing audio file" : "expected exactly one audio file")
    }

    return CLIArguments(localeOverride: localeOverride, outputPath: outputPath, audioPath: positionals[0])
}

func printStderr(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

/// Prints progress to stderr: stage messages once each; transcribing updates
/// rewrite one line on a TTY and throttle to 10% steps when piped.
final class ProgressPrinter: Sendable {
    private struct State {
        var lastMessage = ""
        var inlineActive = false
        var lastDecile = -1
    }

    private let state = Mutex(State())
    private let isTTY = isatty(STDERR_FILENO) != 0

    func handle(_ update: TranscriptionProgress) {
        let line: String? = state.withLock { state in
            if update.stage == .transcribing, let fraction = update.fractionCompleted {
                if isTTY {
                    state.inlineActive = true
                    return "\r\u{1B}[K\(update.message)"
                }
                let decile = Int(fraction * 10)
                guard decile > state.lastDecile else {
                    return nil
                }
                state.lastDecile = decile
                return "\(update.message)\n"
            }

            guard update.message != state.lastMessage else {
                return nil
            }
            state.lastMessage = update.message
            let prefix = state.inlineActive ? "\n" : ""
            state.inlineActive = false
            return "\(prefix)\(update.message)\n"
        }
        if let line {
            FileHandle.standardError.write(Data(line.utf8))
        }
    }

    func finishInlineLine() {
        let needsNewline = state.withLock { state in
            defer { state.inlineActive = false }
            return state.inlineActive
        }
        if needsNewline {
            FileHandle.standardError.write(Data("\n".utf8))
        }
    }
}

@available(macOS 26.0, *)
@main
struct ScribeCLI {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("-h") || arguments.contains("--help") {
            print(usageText)
            return
        }
        if arguments.contains("--version") {
            print("scribe \(scribeVersion)")
            return
        }

        do {
            try await run(parseArguments(arguments))
        } catch let error as CLIError {
            printStderr(error.description)
            if case .usage = error {
                exit(64)
            }
            exit(1)
        } catch {
            printStderr("scribe: \(error.localizedDescription)")
            exit(1)
        }
    }

    private static func run(_ arguments: CLIArguments) async throws {
        let url = URL(fileURLWithPath: arguments.audioPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CLIError.missingFile(arguments.audioPath)
        }

        let printer = ProgressPrinter()
        let result: TranscriptResult
        do {
            result = try await Transcriber().transcribe(fileURL: url, localeOverride: arguments.localeOverride) { update in
                printer.handle(update)
            }
            printer.finishInlineLine()
        } catch {
            printer.finishInlineLine()
            throw error
        }
        printStderr("locale: \(result.locale.identifier)")

        if let outputPath = arguments.outputPath {
            let outputURL = URL(fileURLWithPath: outputPath)
            try TranscriptOutput.write(result.text, to: outputURL)
            printStderr("wrote: \(outputURL.path)")
        } else {
            print(result.text)
        }
    }
}
