import Foundation
import ScribeCore
import Synchronization

let usageText = """
usage: scribe [--locale <id>] [-o <path>] <audio-file>

Transcribe an audio file on-device with Apple Speech. No length limit.
Reads any CoreAudio format (m4a, wav, mp3, aiff, caf, ...). The transcript
goes to stdout; progress and the chosen locale go to stderr. First use of
a locale downloads its speech model (one-time, offline afterwards).

options:
  --locale <id>        skip auto-detection and use this locale (any Apple
                       Speech locale; auto-detection considers ja-JP and en-US)
  -o, --output <path>  write the transcript to <path> instead of stdout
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

@available(macOS 26.0, *)
@main
struct ScribeCLI {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("-h") || arguments.contains("--help") {
            print(usageText)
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

        // Asset preparation fires the same message once per progress tick; print each message once.
        let lastMessage = Mutex("")
        let result = try await Transcriber().transcribe(fileURL: url, localeOverride: arguments.localeOverride) { update in
            let isNew = lastMessage.withLock { last in
                guard last != update.message else {
                    return false
                }
                last = update.message
                return true
            }
            if isNew {
                printStderr(update.message)
            }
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
