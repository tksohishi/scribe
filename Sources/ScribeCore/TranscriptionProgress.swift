import Foundation

public enum TranscriptionStage: Sendable, Equatable {
    case preparing
    case installingAssets
    case detectingLanguage
    case transcribing
    case writing
}

public struct TranscriptionProgress: Sendable, Equatable {
    public let stage: TranscriptionStage
    public let message: String
    public let fractionCompleted: Double?

    public init(stage: TranscriptionStage, message: String, fractionCompleted: Double? = nil) {
        self.stage = stage
        self.message = message
        self.fractionCompleted = fractionCompleted
    }
}

public typealias ProgressHandler = @Sendable (TranscriptionProgress) -> Void
