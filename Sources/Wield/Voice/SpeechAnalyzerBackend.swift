#if arch(arm64)
import AVFoundation
import Speech

@available(macOS 26, *)
@MainActor
final class SpeechAnalyzerBackend: SpeechBackend {
    let needsRollover = false
    private let transcriber: SpeechTranscriber
    private let format: AVAudioFormat
    private let analyzer: SpeechAnalyzer
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private var results: Task<Void, Never>?

    static func installed() async -> SpeechAnalyzerBackend? {
        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.supportedLocale(equivalentTo: .current),
              await SpeechTranscriber.installedLocales.contains(locale) else { return nil }
        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else { return nil }
        return SpeechAnalyzerBackend(transcriber, format)
    }

    private init(_ transcriber: SpeechTranscriber, _ format: AVAudioFormat) {
        self.transcriber = transcriber
        self.format = format
        // Allow about 2.7 seconds of startup at 1024 frames / 48 kHz. Keep memory bounded.
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingOldest(128))
        input = continuation
        analyzer = SpeechAnalyzer(inputSequence: stream, modules: [transcriber])
    }

    func begin(_ report: @escaping SpeechReport) -> (AVAudioPCMBuffer) -> Void {
        results = Task { [transcriber] in
            var committed = ""
            do {
                for try await result in transcriber.results {
                    guard !Task.isCancelled else { return }
                    let text = committed + String(result.text.characters)
                    if result.isFinal { committed = text }
                    report(.partial(text))
                }
                if !Task.isCancelled { report(.final(committed)) }
            } catch {
                if !Task.isCancelled { report(.failed) }
            }
        }
        return Self.feeder(format, input, report)
    }

    // Only the serial tap callback owns this converter. Never retain the engine's borrowed buffer.
    private nonisolated static func feeder(_ format: AVAudioFormat, _ input: AsyncStream<AnalyzerInput>.Continuation,
                                           _ report: @escaping SpeechReport) -> (AVAudioPCMBuffer) -> Void {
        var converter: AVAudioConverter?
        return { buffer in
            guard buffer.frameLength > 0 else { return }
            let rate = buffer.format.sampleRate
            guard rate.isFinite, rate > 0,
                  let capacity = AVAudioFrameCount(exactly: ceil(Double(buffer.frameLength) * format.sampleRate / rate)),
                  capacity > 0 else {
                Task { @MainActor in report(.interrupted) }
                return
            }
            if converter?.inputFormat != buffer.format {
                converter = AVAudioConverter(from: buffer.format, to: format)
            }
            guard let converter, let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
                Task { @MainActor in report(.interrupted) }
                return
            }
            var supplied = false
            let status = converter.convert(to: output, error: nil) { _, state in
                if supplied { state.pointee = .noDataNow; return nil }
                supplied = true
                state.pointee = .haveData
                return buffer
            }
            if status == .error {
                Task { @MainActor in report(.interrupted) }
            } else if output.frameLength > 0, case .dropped = input.yield(AnalyzerInput(buffer: output)) {
                // Audio loss invalidates the utterance. Never route an incomplete command.
                Task { @MainActor in report(.interrupted) }
            }
        }
    }

    func endAudio() {
        input.finish()
        Task { [analyzer] in
            do { try await analyzer.finalizeAndFinishThroughEndOfInput() }
            catch { await analyzer.cancelAndFinishNow() }
        }
    }

    func cancel() {
        input.finish()
        results?.cancel()
        Task { [analyzer] in await analyzer.cancelAndFinishNow() }
    }
}
#endif
