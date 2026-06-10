import Foundation

public enum TranscriptOutput {
    public static func write(_ text: String, to outputURL: URL) throws {
        do {
            try text.write(to: outputURL, atomically: true, encoding: .utf8)
        } catch {
            throw ScribeError.outputWriteFailed(outputURL, error.localizedDescription)
        }
    }
}
