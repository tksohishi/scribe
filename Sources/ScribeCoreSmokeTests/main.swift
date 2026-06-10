import Foundation
import ScribeCore

enum SmokeTestError: Error, CustomStringConvertible {
    case failed(String)

    var description: String {
        switch self {
        case .failed(let message):
            message
        }
    }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    guard condition() else {
        throw SmokeTestError.failed(message)
    }
}

let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
defer {
    try? FileManager.default.removeItem(at: root)
}

let outputURL = root.appendingPathComponent("out.txt")
try TranscriptOutput.write("transcript text", to: outputURL)
let readBack = try String(contentsOf: outputURL, encoding: .utf8)
try expect(readBack == "transcript text", "written transcript mismatch")

do {
    try TranscriptOutput.write("x", to: root.appendingPathComponent("missing/out.txt"))
    try expect(false, "write into a missing directory should throw")
} catch let error as ScribeError {
    guard case .outputWriteFailed = error else {
        throw SmokeTestError.failed("unexpected error: \(error)")
    }
}

print("ScribeCore smoke tests passed")
