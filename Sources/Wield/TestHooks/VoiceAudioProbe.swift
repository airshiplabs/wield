#if WIELD_TEST_HOOKS
import AppKit
import AVFoundation
import WieldCore

/// Exercise the real shortcut and session code with no permission requests or live audio.
@MainActor
enum VoiceAudioProbe {
    private final class Input: SpeechTranscribing {
        var isRunning = false
        var needsRollover = false
        var starts = 0
        var finishes = 0
        var report: SpeechReport?

        func start(_ report: @escaping SpeechReport) throws -> Bool {
            self.report = report
            starts += 1
            isRunning = true
            return false
        }

        func finishInput() { isRunning = false; finishes += 1 }
        func cancel() { isRunning = false }
    }

    private final class OfflineBackend: SpeechBackend {
        let needsRollover = false
        var ended = false
        var cancelled = false
        func begin(_ report: @escaping SpeechReport) -> (AVAudioPCMBuffer) -> Void { { _ in } }
        func endAudio() { ended = true }
        func cancel() { cancelled = true }
    }

    private static func shutdown(finish: Bool) throws -> Bool {
        let graph = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
        try graph.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1024)
        let input = graph.inputNode
        guard input.setManualRenderingInputPCMFormat(format, inputBlock: { _ in nil }) else { return false }
        graph.connect(input, to: graph.mainMixerNode, format: format)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { _, _ in }
        try graph.start()
        let backend = OfflineBackend()
        let session = Microphone(offline: graph, backend: backend)
        guard graph.isRunning else { return false }
        if finish { session.finishInput() } else { session.cancel() }
        return !graph.isRunning && backend.ended == finish && backend.cancelled != finish
    }

    static func run() async throws -> [String: Bool] {
        let combo = KeyCombo.standard
        let center = HotKeyCenter.shared
        let input = Input()
        let listener = SpeechListener { input }
        var partial = ""
        var result: SpeechDrainPolicy.Result?
        var interrupted = false
        var warned = false
        var observed: [String: Bool] = [:]
        observed["speaker"] = VoiceSpeaker.spokenText("one\u{202e}\n\u{0}two") == "one two"
            && VoiceSpeaker.spokenText(String(repeating: "a", count: 300)).count == 240
        observed["finishEngine"] = try shutdown(finish: true)
        observed["cancelEngine"] = try shutdown(finish: false)

        func waitForStart(_ source: Input) async throws {
            let deadline = ContinuousClock.now + .seconds(1)
            while !source.isRunning && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(5))
            }
        }

        func key(_ down: Bool) throws {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(combo.keyCode), keyDown: down)
            else { throw ControlError("Missing shortcut") }
            event.flags = down ? [.maskControl, .maskAlternate] : []
            try Headless.deliver(event)
        }

        func begin() {
            result = nil
            interrupted = false
            listener.start(onText: { partial = $0 }, onEchoCancellation: { warned = !$0 }) { value, failure in
                result = value
                interrupted = failure != nil
            }
        }

        var acceptPress = true
        let token = try listener.register(combo) { if acceptPress { begin() } }
        defer { listener.cancel() }
        try key(true)
        try key(true)
        try await waitForStart(input)
        input.report?(.partial("voice-fixture"))
        observed["press"] = input.isRunning && input.starts == 1 && partial == "voice-fixture" && warned
        try key(false)
        observed["release"] = !input.isRunning && input.finishes == 1 && result == nil
        input.report?(.final("voice-fixture-final"))
        observed["final"] = result == .final("voice-fixture-final") && !SpeechListener.busy

        try key(true)
        try await waitForStart(input)
        let stale = input.report
        listener.cancel()
        try key(false)
        observed["cancel"] = !input.isRunning && result == nil && input.finishes == 1
        try key(true)
        try await waitForStart(input)
        stale?(.final("stale"))
        observed["stale"] = result == nil && input.isRunning && partial != "stale"
        center.simulatedKeys.remove(combo.keyCode)
        try await Task.sleep(for: .milliseconds(240))
        observed["watchdog"] = interrupted && !input.isRunning && !SpeechListener.busy

        try key(true)
        try key(false)
        let count = input.starts
        await Task.yield()
        observed["early"] = !input.isRunning && input.starts == count && !SpeechListener.busy

        try key(true)
        try await waitForStart(input)
        input.report?(.partial("draft"))
        let release = ContinuousClock.now
        try key(false)
        let timeoutLimit = ContinuousClock.now + SpeechDrainPolicy.grace + .seconds(1)
        while result == nil && ContinuousClock.now < timeoutLimit {
            try await Task.sleep(for: .milliseconds(5))
        }
        observed["timeout"] = result == .draft("draft") && !input.isRunning && !SpeechListener.busy
            && release.duration(to: .now) >= SpeechDrainPolicy.grace

        try key(true)
        try await waitForStart(input)
        let before = input.starts
        input.report?(.configurationChanged)
        try await waitForStart(input)
        observed["recovery"] = input.starts == before + 1 && input.isRunning
        SystemSleepLockObserver.shared.interrupt()
        observed["lock"] = !input.isRunning && interrupted && !SpeechListener.busy
        try key(false)

        begin()
        try await waitForStart(input)
        let other = Input()
        let chat = SpeechListener { other }
        chat.start(waitForRelease: false, onText: { _ in }, onEnd: { _, _ in })
        try await waitForStart(other)
        listener.cancel()
        observed["exclusive"] = interrupted && !input.isRunning && other.isRunning
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
        observed["sleep"] = !other.isRunning && !SpeechListener.busy

        try key(true)
        try await waitForStart(input)
        input.report?(.final("first"))
        try await waitForStart(input)
        observed["segment"] = result == nil && input.isRunning
        try key(false)
        input.report?(.final("second"))
        observed["combined"] = result == .final("first second") && !input.isRunning

        try key(true)
        try await waitForStart(input)
        begin()
        try await waitForStart(input)
        try key(false)
        observed["oldRelease"] = input.isRunning
        listener.cancel()

        try key(true)
        try await waitForStart(input)
        input.report?(.final("  "))
        observed["blankHold"] = !SpeechListener.busy && interrupted && !input.isRunning
        try key(false)
        listener.cancel()

        try key(true)
        try await waitForStart(input)
        try key(false)
        input.report?(.partial("partial"))
        input.report?(.interrupted)
        observed["audioLoss"] = result == .empty && interrupted && !SpeechListener.busy

        try key(true)
        try await waitForStart(input)
        try key(false)
        acceptPress = false
        try key(true)
        center.simulatedKeys.remove(combo.keyCode)
        try await Task.sleep(for: .milliseconds(240))
        input.report?(.final("preserved"))
        observed["declined"] = !interrupted && result == .final("preserved")
        center.unregister(token)

        let toggle = try listener.register(combo, mode: .toggle, onPress: begin)
        try key(true)
        try await waitForStart(input)
        center.simulatedKeys.remove(combo.keyCode)
        try await Task.sleep(for: .milliseconds(240))
        observed["toggleLost"] = input.isRunning && !interrupted
        try key(true)
        input.report?(.final("toggle"))
        observed["toggleFinish"] = result == .final("toggle") && !SpeechListener.busy
        center.simulatedKeys.remove(combo.keyCode)
        center.unregister(toggle)
        listener.cancel()

        // Accelerate the legacy timer for segment one, then deliver the recognizer final by hand.
        for releaseDuringDrain in [false, true] {
            let first = Input()
            first.needsRollover = true
            let second = Input()
            let session = SpeechListener(rolloverInterval: .zero) { first.starts == 0 ? first : second }
            var transcript: SpeechDrainPolicy.Result?
            let hold = try session.register(combo) {
                session.start(onText: { _ in }) { value, _ in transcript = value }
            }
            defer { center.unregister(hold); session.cancel() }
            try key(true)
            let deadline = ContinuousClock.now + .seconds(1)
            while first.finishes == 0 && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(5))
            }
            let draining = first.finishes == 1 && !first.isRunning && second.starts == 0 && transcript == nil
            if releaseDuringDrain { try key(false) }
            first.report?(.final("first"))
            if releaseDuringDrain {
                observed["midRollover"] = draining && transcript == .final("first")
                    && !SpeechListener.busy && second.starts == 0
            } else {
                try await waitForStart(second)
                try key(false)
                second.report?(.final("second"))
                observed["rollover"] = draining && transcript == .final("first second")
                    && second.finishes == 1 && !second.isRunning && !SpeechListener.busy
            }
        }

        let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
        let model = ChatViewModel(chip: nil, appState: AppState(), contextTask: Task { nil }, listener: chat)
        model.inputMode = .typing
        model.draft = "Existing"
        model.toggleInputMode()
        try await waitForStart(other)
        other.report?(.partial("words"))
        observed["chat"] = model.draft == "Existing words" && model.isListening && model.echoWarning != nil
        other.report?(.final("words."))
        try await waitForStart(other)
        other.report?(.partial("More"))
        observed["continue"] = model.draft == "Existing words. More" && other.isRunning
        model.toggleInputMode()
        other.report?(.partial("stale"))
        observed["typing"] = model.inputMode == .typing && !other.isRunning && model.echoWarning == nil
            && model.draft == "Existing words. More"
        model.toggleInputMode()
        try await waitForStart(other)
        model.endDictation()
        observed["close"] = !model.isListening && !other.isRunning && !SpeechListener.busy

        for blank in ["", "  "] {
            model.inputMode = .speech
            model.beginInput()
            try await waitForStart(other)
            other.report?(.final(blank))
            observed[blank.isEmpty ? "emptyChat" : "blankChat"] = !model.isListening && !other.isRunning
                && !SpeechListener.busy && model.inputMode == .typing && model.draft == "Existing words. More"
            model.endDictation()
        }

        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 128)!
        buffer.frameLength = 128
        let samples = buffer.floatChannelData![0]
        samples.update(repeating: 0, count: 128)
        let silent = AudioLevelMeter.level(buffer)
        samples.update(repeating: 0.1, count: 128)
        observed["meter"] = silent == 0 && abs(AudioLevelMeter.level(buffer) - 2.0 / 3) < 0.001
        return observed
    }
}
#endif
