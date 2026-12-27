import Foundation

public enum VoiceActivationMode: String, Codable, CaseIterable, Sendable {
    case holdToTalk, toggle, wakeWord

    public init() { self = .holdToTalk }

    public enum Action: Sendable { case start, finish }

    public func press(listening: Bool) -> Action? {
        switch self {
        case .holdToTalk: listening ? nil : .start
        case .toggle: listening ? .finish : .start
        case .wakeWord: nil
        }
    }

    public var release: Action? { self == .holdToTalk ? .finish : nil }
}

/// Wake only arms listening. Never use the wake utterance as a command.
public struct WakeWordDetector: Sendable {
    private let phrase: [Substring]
    private var suppressed = false
    private var eligible: Duration = .zero

    public init(phrase: String) { self.phrase = Self.words(phrase) }

    private static func words(_ text: String) -> [Substring] {
        text.lowercased().split { $0.isWhitespace || $0.isPunctuation }
    }

    public mutating func nextUtterance() { suppressed = false }

    /// Use monotonic elapsed time. Suppress the entire utterance if it overlaps playback.
    public mutating func matches(_ text: String, at time: Duration, speaking: Bool) -> Bool {
        if speaking { eligible = max(eligible, time + .seconds(2)) }
        if time < eligible { suppressed = true }
        guard !suppressed, !phrase.isEmpty, Self.words(text) == phrase else { return false }
        suppressed = true
        eligible = time + .seconds(2)
        return true
    }
}

public enum SpeechDrainPolicy {
    public static let grace: Duration = .milliseconds(650)
    public enum Result: Equatable, Sendable {
        case final(String), draft(String), empty
    }

    public static func result(final: String?, partial: String, elapsed: Duration) -> Result {
        if elapsed < grace, let final, !final.allSatisfy(\.isWhitespace) { return .final(final) }
        return partial.allSatisfy(\.isWhitespace) ? .empty : .draft(partial)
    }
}
