import AVFoundation
import Speech

enum SpeechEvent: Sendable {
    case partial(String), final(String), level(Float), failed, interrupted, configurationChanged
}

typealias SpeechReport = @MainActor @Sendable (SpeechEvent) -> Void

@MainActor
protocol SpeechTranscribing: AnyObject {
    var isRunning: Bool { get }
    var needsRollover: Bool { get }
    /// Returns whether echo cancellation is in use.
    func start(_ report: @escaping SpeechReport) throws -> Bool
    func finishInput()
    func cancel()
}

@MainActor
protocol SpeechBackend: AnyObject {
    var needsRollover: Bool { get }
    func begin(_ report: @escaping SpeechReport) -> (AVAudioPCMBuffer) -> Void
    func endAudio()
    func cancel()
}

enum AudioLevelMeter {
    /// Map the first channel's RMS from -60...0 dBFS into the meter's unit interval.
    static func level(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) {
            let sample = samples[index * buffer.stride]
            sum += sample * sample
        }
        let power = sum / Float(buffer.frameLength)
        guard power.isFinite, power > 0 else { return 0 }
        return min(1, max(0, 1 + log10(power) / 6))
    }
}

@MainActor
final class Microphone: SpeechTranscribing {
    private let backend: any SpeechBackend
    private var engine: AVAudioEngine?
    private var changes: NSObjectProtocol?
    var isRunning: Bool { engine?.isRunning == true }
    var needsRollover: Bool { backend.needsRollover }

    private init(_ backend: any SpeechBackend) { self.backend = backend }

    #if WIELD_TEST_HOOKS
    convenience init(offline graph: AVAudioEngine, backend: any SpeechBackend) {
        precondition(graph.isInManualRenderingMode)
        self.init(backend)
        engine = graph
    }
    #endif

    static func authorized() async throws -> Microphone {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard status == .authorized else { throw SpeechFailure.speechNotAllowed }
        try Task.checkCancellation()
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw SpeechFailure.microphoneNotAllowed }
        try Task.checkCancellation()
        #if arch(arm64)
        if #available(macOS 26, *), let analyzer = await SpeechAnalyzerBackend.installed() {
            return Microphone(analyzer)
        }
        #endif
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else { throw SpeechFailure.unavailable }
        return Microphone(LocalRecognizer(recognizer))
    }

    func start(_ report: @escaping SpeechReport) throws -> Bool {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
              SFSpeechRecognizer.authorizationStatus() == .authorized else { throw SpeechFailure.unavailable }
        let feed = backend.begin(report)
        do {
            try open(processed: true, feed: feed, report: report)
        } catch {
            try open(processed: false, feed: feed, report: report)
        }
        return engine?.inputNode.isVoiceProcessingEnabled == true
    }

    private func open(processed: Bool, feed: @escaping (AVAudioPCMBuffer) -> Void, report: @escaping SpeechReport) throws {
        let graph = AVAudioEngine()
        let input = graph.inputNode
        if processed { try input.setVoiceProcessingEnabled(true) }
        let format = input.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else { throw SpeechFailure.unavailable }
        Self.tap(input, format: format, feed: feed, report: report)
        graph.prepare()
        do {
            try graph.start()
        } catch {
            input.removeTap(onBus: 0)
            graph.stop()
            throw error
        }
        engine = graph
        changes = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: graph, queue: nil
        ) { _ in Task { @MainActor in report(.configurationChanged) } }
    }

    private nonisolated static func tap(_ input: AVAudioInputNode, format: AVAudioFormat,
                                        feed: @escaping (AVAudioPCMBuffer) -> Void, report: @escaping SpeechReport) {
        var next = ContinuousClock.now
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            feed(buffer)
            let now = ContinuousClock.now
            if now >= next {
                next = now + .milliseconds(100)
                let level = AudioLevelMeter.level(buffer)
                Task { @MainActor in report(.level(level)) }
            }
        }
    }

    private func close() {
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        guard let engine else { return }
        // Reconfiguration can stop a graph without uninstalling its tap.
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        precondition(!engine.isRunning)
        self.engine = nil
    }

    func finishInput() {
        close()
        backend.endAudio()
    }

    func cancel() {
        close()
        backend.cancel()
    }
}

@MainActor
private final class LocalRecognizer: SpeechBackend {
    let needsRollover = true
    private let recognizer: SFSpeechRecognizer
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private var task: SFSpeechRecognitionTask?

    init(_ recognizer: SFSpeechRecognizer) {
        self.recognizer = recognizer
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
    }

    func begin(_ report: @escaping SpeechReport) -> (AVAudioPCMBuffer) -> Void {
        task = Self.recognize(recognizer, request, report)
        return request.append
    }

    private nonisolated static func recognize(_ recognizer: SFSpeechRecognizer, _ request: SFSpeechAudioBufferRecognitionRequest,
                                               _ report: @escaping SpeechReport) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let event: SpeechEvent
            if error != nil { event = .failed }
            else if let result {
                let text = result.bestTranscription.formattedString
                event = result.isFinal ? .final(text) : .partial(text)
            } else { return }
            Task { @MainActor in report(event) }
        }
    }

    func endAudio() { request.endAudio() }
    func cancel() { task?.cancel() }
}
