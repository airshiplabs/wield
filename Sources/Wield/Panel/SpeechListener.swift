import Foundation
import WieldCore

enum SpeechFailure: LocalizedError {
    case speechNotAllowed, microphoneNotAllowed, unavailable, interrupted

    var errorDescription: String? {
        switch self {
        case .speechNotAllowed:
            "Speech Recognition is off for Wield. Turn it on in System Settings > Privacy & Security."
        case .microphoneNotAllowed:
            "The microphone is off for Wield. Turn it on in System Settings > Privacy & Security."
        case .unavailable:
            "On-device speech is unavailable. Type your request instead."
        case .interrupted:
            "Speech input stopped. Start listening again when ready."
        }
    }
}

/// Each client owns its cancellation handle. Exactly one may be authorizing, recording or draining.
@MainActor
final class SpeechListener {
    private static var active: SpeechListener?
    static var busy: Bool { active != nil }
    static func interruptActive() { active?.complete(.empty, .interrupted) }

    private let rolloverInterval: Duration
    private let prepare: @MainActor () async throws -> any SpeechTranscribing
    private var input: (any SpeechTranscribing)?
    private var work: Task<Void, Never>?
    private var generation = 0
    var canBegin: (() -> Bool)?
    var onClose: (() -> Void)?
    private var activation = 0
    private var drainStart: ContinuousClock.Instant?
    private var rolling = false
    private var waitForRelease = false
    private var prefix = ""
    private var partial = ""
    private var draftOnly = false
    private var recovered = false
    private var onText: ((String) -> Void)?
    private var onLevel: ((Float) -> Void)?
    private var onEchoCancellation: ((Bool) -> Void)?
    private var onEnd: ((SpeechDrainPolicy.Result, SpeechFailure?) -> Void)?

    init(rolloverInterval: Duration = .seconds(50),
         prepare: @escaping @MainActor () async throws -> any SpeechTranscribing = { try await Microphone.authorized() }) {
        self.rolloverInterval = rolloverInterval
        self.prepare = prepare
    }

    /// The caller supplies the indicator and callbacks before allowing capture.
    func register(_ combo: KeyCombo, mode: VoiceActivationMode = .holdToTalk,
                  onPress: @escaping () -> Void) throws -> HotKeyCenter.Token {
        var pressed: Int?
        let press = { [weak self] in
            guard let self else { return }
            switch mode.press(listening: Self.active === self && (self.drainStart == nil || self.rolling)) {
            case .start:
                let previous = self.activation
                onPress()
                pressed = self.activation != previous ? self.activation : nil
            case .finish: self.finishInput()
            case nil: break
            }
        }
        guard mode.release == .finish else {
            return try HotKeyCenter.shared.register(combo, action: press)
        }
        return try HotKeyCenter.shared.register(combo, onPress: press, onRelease: { [weak self] in
            defer { pressed = nil }
            guard let self, pressed == self.activation else { return }
            self.finishInput()
        }, onLostRelease: { [weak self] in
            defer { pressed = nil }
            guard let self, pressed == self.activation, Self.active === self else { return }
            self.complete(.empty, .interrupted)
        })
    }

    func start(
        waitForRelease: Bool = true,
        onText: @escaping (String) -> Void,
        onLevel: @escaping (Float) -> Void = { _ in },
        onEchoCancellation: @escaping (Bool) -> Void = { _ in },
        onEnd: @escaping (SpeechDrainPolicy.Result, SpeechFailure?) -> Void
    ) {
        cancel()
        Self.interruptActive()
        guard !Self.busy else { onEnd(.empty, .interrupted); return }
        activation += 1
        Self.active = self
        _ = SystemSleepLockObserver.shared
        VoiceSpeaker.shared.stop()
        self.waitForRelease = waitForRelease
        self.onText = onText
        self.onLevel = onLevel
        self.onEchoCancellation = onEchoCancellation
        self.onEnd = onEnd
        beginSegment()
    }

    private func beginSegment() {
        let current = generation
        work = Task { [weak self] in
            guard let self, current == generation else { return }
            do {
                let source = try await prepare()
                guard current == generation else { source.cancel(); return }
                guard canBegin?() != false, !VoiceSpeaker.shared.isSpeaking else { source.cancel(); throw SpeechFailure.interrupted }
                input = source
                let processed = try source.start { [weak self] event in
                    guard let self, current == self.generation else { return }
                    self.receive(event)
                }
                guard current == generation else { return }
                onEchoCancellation?(processed)
                if source.needsRollover {
                    try await Task.sleep(for: rolloverInterval)
                    if current == generation { drain(rollover: true) }
                }
            } catch {
                if current == generation, !Task.isCancelled {
                    complete(.empty, error as? SpeechFailure ?? .unavailable)
                }
            }
        }
    }

    /// Release closes the device synchronously. Only the current recognizer may still report.
    func finishInput() {
        guard Self.active === self else { return }
        rolling = false
        if input == nil {
            complete(prefix.isEmpty ? .empty : (draftOnly ? .draft(prefix) : .final(prefix)), nil)
            return
        }
        if drainStart == nil { drain(rollover: false) }
    }

    private func drain(rollover: Bool) {
        let current = generation
        rolling = rollover
        let start = ContinuousClock.now
        drainStart = start
        work?.cancel()
        input?.finishInput()
        if !rollover { onClose?() }
        guard current == generation else { return }
        precondition(input?.isRunning != true)
        work = Task { [weak self] in
            do { try await Task.sleep(until: start + SpeechDrainPolicy.grace, clock: .continuous) }
            catch { return }
            guard let self, current == self.generation else { return }
            self.finishSegment(nil)
        }
    }

    private func receive(_ event: SpeechEvent) {
        if let drainStart, drainStart.duration(to: .now) >= SpeechDrainPolicy.grace {
            finishSegment(nil)
            return
        }
        switch event {
        case .partial(let text):
            partial = text
            onText?(Dictation.draft(base: prefix, heard: text))
        case .final(let text):
            if drainStart == nil {
                // Silence can end recognition immediately. Restarting here would repeatedly open the mic.
                guard !text.allSatisfy(\.isWhitespace) else { complete(.empty, .interrupted); return }
                rolling = waitForRelease
            }
            finishSegment(text)
        case .level(let level):
            if drainStart == nil { onLevel?(level) }
        case .configurationChanged:
            guard drainStart == nil else { return }
            guard !recovered else { complete(.empty, .interrupted); return }
            recovered = true
            rolling = true
            finishSegment(nil)
        case .interrupted:
            complete(.empty, .interrupted)
        case .failed:
            if drainStart != nil { finishSegment(nil) }
            else { complete(.empty, .unavailable) }
        }
    }

    private func finishSegment(_ final: String?) {
        let result = SpeechDrainPolicy.result(final: final, partial: partial, elapsed: drainStart?.duration(to: .now) ?? .zero)
        switch result {
        case .final(let text): prefix = Dictation.draft(base: prefix, heard: text)
        case .draft(let text):
            draftOnly = true
            prefix = Dictation.draft(base: prefix, heard: text)
        case .empty: break
        }
        let current = generation
        if !prefix.isEmpty { onText?(prefix) }
        guard current == generation else { return } // Editing Chat's draft can start a new generation.
        if rolling {
            resetSegment()
            beginSegment()
        } else {
            complete(prefix.isEmpty ? .empty : (draftOnly ? .draft(prefix) : .final(prefix)), nil)
        }
    }

    private func resetSegment() {
        generation += 1
        work?.cancel()
        work = nil
        input?.cancel()
        precondition(input?.isRunning != true)
        input = nil
        partial = ""
        rolling = false
        drainStart = nil
    }

    private func complete(_ result: SpeechDrainPolicy.Result, _ failure: SpeechFailure?) {
        let callback = onEnd
        cancel()
        callback?(result, failure)
    }

    func cancel() {
        resetSegment()
        if Self.active === self { Self.active = nil }
        prefix = ""
        draftOnly = false
        recovered = false
        onText = nil
        onEnd = nil
        onLevel = nil
        onEchoCancellation = nil
    }
}
