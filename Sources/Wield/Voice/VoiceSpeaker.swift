import AppKit
import AVFoundation
import WieldCore

/// Only the matching utterance can complete a reply. A Settings preview shares the synthesizer.
private final class ReplyPlayback: NSObject, AVSpeechSynthesizerDelegate {
    private let id: ObjectIdentifier
    private let finished: @MainActor @Sendable () -> Void

    init(_ utterance: AVSpeechUtterance, finished: @escaping @MainActor @Sendable () -> Void) {
        id = ObjectIdentifier(utterance)
        self.finished = finished
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard ObjectIdentifier(utterance) == id else { return }
        Task { @MainActor [finished] in finished() }
    }
}

@MainActor
final class VoiceSpeaker {
    static let shared = VoiceSpeaker()
    private var synthesizer: AVSpeechSynthesizer?
    private var playback: ReplyPlayback?
    private init() {}

    var isSpeaking: Bool { synthesizer?.isSpeaking == true }

    static func spokenText(_ text: String, limit: Int = 240) -> String {
        let clean = text.unicodeScalars.prefix(limit * 4).filter {
            $0.properties.isWhitespace || ($0.properties.generalCategory != .format && $0.properties.generalCategory != .control)
        }
        return TextFlattening.snippet(String(clean), limit: limit)
    }

    /// Never overlap playback with microphone access, even on devices with echo cancellation.
    @discardableResult
    func speak(_ text: String, voiceID: String? = nil,
               finished: (@MainActor @Sendable () -> Void)? = nil) -> Bool {
        guard !SpeechListener.busy, !NSWorkspace.shared.isVoiceOverEnabled else { return false }
        let line = Self.spokenText(text)
        guard !line.isEmpty else { return false }
        _ = SystemSleepLockObserver.shared
        let utterance = AVSpeechUtterance(string: line)
        if let voiceID { utterance.voice = AVSpeechSynthesisVoice(identifier: voiceID) }
        if synthesizer == nil { synthesizer = AVSpeechSynthesizer() }
        if let finished {
            playback = ReplyPlayback(utterance, finished: finished)
            synthesizer?.delegate = playback
        }
        synthesizer?.speak(utterance)
        return true
    }

    func stop() {
        playback = nil
        synthesizer?.stopSpeaking(at: .immediate)
    }
}
