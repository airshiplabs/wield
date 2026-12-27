import AppKit
import AVFoundation
import WieldCore

@MainActor
final class VoiceSpeaker {
    static let shared = VoiceSpeaker()
    private var synthesizer: AVSpeechSynthesizer?
    private init() {}

    var isSpeaking: Bool { synthesizer?.isSpeaking == true }

    /// Never overlap playback with microphone access, even on devices with echo cancellation.
    func speak(_ text: String, voiceID: String? = nil) {
        guard !SpeechListener.busy, !NSWorkspace.shared.isVoiceOverEnabled else { return }
        let line = TextFlattening.snippet(text, limit: 240)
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
