import Testing
import WieldCore

@Suite struct VoiceConfigTests {
    @Test func microphoneRequiresExplicitActivation() {
        #expect(VoiceActivationMode() == .holdToTalk)
        #expect(VoiceActivationMode.holdToTalk.press(listening: false) == .start)
        #expect(VoiceActivationMode.holdToTalk.press(listening: true) == nil)
        #expect(VoiceActivationMode.holdToTalk.release == .finish)
        #expect(VoiceActivationMode.toggle.press(listening: false) == .start)
        #expect(VoiceActivationMode.toggle.press(listening: true) == .finish)
        #expect(VoiceActivationMode.toggle.release == nil)
        #expect(VoiceActivationMode.wakeWord.press(listening: false) == nil)
        #expect(VoiceActivationMode.wakeWord.release == nil)
    }
}
