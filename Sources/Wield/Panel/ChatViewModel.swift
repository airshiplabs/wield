import AppKit
import Observation
import WieldCore

struct ChatChip {
    let icon: NSImage?
    let title: String
    let snippet: String?
}

@MainActor
@Observable
final class ChatViewModel {
    var messages: [ChatMessage] = []
    var draft = ""
    var isStreaming = false
    var errorText: String?
    var focusRequests = 0
    var inputMode: InputMode
    var isListening = false
    var echoWarning: String?
    let capture: ActivityCapture?
    let chip: ChatChip?
    let appState: AppState

    @ObservationIgnored var onClose: () -> Void = {}
    @ObservationIgnored var onOpenSettings: () -> Void = {}
    @ObservationIgnored private let contextTask: Task<PointContext?, Never>
    @ObservationIgnored private var streamTask: Task<Void, Never>?
    @ObservationIgnored private let listener: SpeechListener
    @ObservationIgnored private var dictationBase = ""
    @ObservationIgnored private var lastDictated = ""

    init(chip: ChatChip?, appState: AppState, contextTask: Task<PointContext?, Never>,
         capture: ActivityCapture? = nil, listener: SpeechListener = SpeechListener()) {
        self.capture = capture
        self.listener = listener
        self.chip = chip
        self.appState = appState
        self.contextTask = contextTask
        inputMode = appState.defaultInputMode
    }

    var canSend: Bool {
        !isStreaming && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func send() {
        guard canSend else { return }
        let token = appState.activity.token
        let connectionID = appState.settings.selected?.id
        let connection: any Connection
        do {
            connection = try appState.makeSelectedConnection()
        } catch {
            errorText = error.localizedDescription
            capture?.finish(.failed, in: appState.activity, token: token)
            return
        }
        errorText = nil
        messages.append(ChatMessage(role: .user, text: draft.trimmingCharacters(in: .whitespacesAndNewlines)))
        draft = ""
        if inputMode == .speech { startDictation() }
        let history = messages
        let reply = ChatMessage(role: .assistant, text: "")
        messages.append(reply)
        isStreaming = true

        streamTask = Task {
            let watch = Stopwatch("send-to-first-token")
            var sawFirstToken = false
            do {
                let request = ChatRequest(context: await contextTask.value, messages: history)
                for try await event in connection.reply(to: request) {
                    switch event {
                    case let .model(name):
                        if let connectionID { appState.reportedModels[connectionID] = name }
                    case let .text(piece):
                        if !sawFirstToken {
                            sawFirstToken = true
                            watch.stop()
                        }
                        append(piece, to: reply.id)
                    }
                }
            } catch {
                if !Task.isCancelled { errorText = error.localizedDescription }
            }
            messages.removeAll { $0.id == reply.id && $0.text.isEmpty }
            isStreaming = false
            capture?.finish(Task.isCancelled ? .cancelled : errorText == nil ? .completed : .failed,
                            in: appState.activity, token: token)
        }
    }

    func stop() {
        streamTask?.cancel()
    }

    func beginInput() {
        if inputMode == .speech { startDictation() }
    }

    func toggleInputMode() {
        inputMode = inputMode.toggled
        if inputMode == .speech { startDictation() } else { endDictation() }
        focusRequests += 1
    }

    func endDictation() {
        listener.cancel()
        VoiceSpeaker.shared.stop()
        echoWarning = nil
        isListening = false
    }

    private func startDictation() {
        dictationBase = draft
        lastDictated = draft
        echoWarning = nil
        isListening = true
        listener.start(
            waitForRelease: false,
            onText: { [weak self] in self?.heard($0) },
            onEchoCancellation: { [weak self] enabled in
                self?.echoWarning = enabled ? nil : "Echo cancellation is unavailable. Use headphones to avoid picking up speaker audio."
            },
            onEnd: { [weak self] _, failure in self?.dictationEnded(failure) }
        )
    }

    private func heard(_ text: String) {
        if draft != lastDictated {
            startDictation()
            return
        }
        draft = Dictation.draft(base: dictationBase, heard: text)
        lastDictated = draft
    }

    private func dictationEnded(_ failure: SpeechFailure?) {
        isListening = false
        echoWarning = nil
        if let failure {
            errorText = failure.localizedDescription
            inputMode = .typing
        } else if inputMode == .speech {
            startDictation()
        }
    }

    private func append(_ piece: String, to id: UUID) {
        guard let index = messages.lastIndex(where: { $0.id == id }) else { return }
        messages[index].text += piece
    }
}
