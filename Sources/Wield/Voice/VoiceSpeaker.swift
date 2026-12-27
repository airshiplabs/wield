import AppKit
import AVFoundation
import WieldCore

@MainActor
final class VoiceSpeaker {
    static let shared = VoiceSpeaker()
    private var synthesizer: AVSpeechSynthesizer?
    private init() {}

    var isSpeaking: Bool { synthesizer?.isSpeaking == true }

    static func spokenText(_ text: String) -> String {
        let limit = 240
        let clean = text.unicodeScalars.prefix(limit * 4).filter {
            $0.properties.isWhitespace || ($0.properties.generalCategory != .format && $0.properties.generalCategory != .control)
        }
        return TextFlattening.snippet(String(clean), limit: limit)
    }

    /// Never overlap playback with microphone access, even on devices with echo cancellation.
    func speak(_ text: String, voiceID: String? = nil) {
        guard !SpeechListener.busy, !NSWorkspace.shared.isVoiceOverEnabled else { return }
        let line = Self.spokenText(text)
        guard !line.isEmpty else { return }
        _ = SystemSleepLockObserver.shared
        let utterance = AVSpeechUtterance(string: line)
        if let voiceID { utterance.voice = AVSpeechSynthesisVoice(identifier: voiceID) }
        if synthesizer == nil { synthesizer = AVSpeechSynthesizer() }
        synthesizer?.speak(utterance)
    }

    func stop() {
        synthesizer?.stopSpeaking(at: .immediate)
    }
}
