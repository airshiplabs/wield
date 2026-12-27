import AppKit
import os
import WieldCore

/// The main actor issues one permission per verified click. Queue-bound AX writes check
/// the same cancellation flag even after the calling Swift task has been cancelled.
final class VoiceAuthorization: Sendable {
    private let step: ActionStep
    private let pid: pid_t
    private let expires: ContinuousClock.Instant
    private let revoked = OSAllocatedUnfairLock(initialState: false)

    fileprivate init(_ step: ActionStep, pid: pid_t, expires: ContinuousClock.Instant) {
        self.step = step
        self.pid = pid
        self.expires = expires
    }

    func permits(_ action: ActionStep, pid: pid_t) -> Bool {
        self.pid == pid && step == action && .now < expires && !revoked.withLock { $0 }
    }

    fileprivate func revoke() { revoked.withLock { $0 = true } }
}

@MainActor
final class VoiceControlCoordinator: NSObject {
    private struct Pending {
        let id: VoiceSessionState.ApprovalID
        let step: ActionStep
        let scene: VoiceScene
        let expires: ContinuousClock.Instant
        let finishes: Bool
    }

    private let bar: VoiceBar
    private let state: AppState
    private let listener: SpeechListener
    private let watcher = InputWatcher()
    private let desktop: VoiceDesktop
    private var shortcut: HotKeyCenter.Token?
    private var task: Task<Void, Never>?
    private var monitor: Task<Void, Never>?
    private var pending: Pending?
    private var permission: VoiceAuthorization?
    private var loop = TaskLoop(origin: .voiceWholeScreen)
    private var messages: [ChatMessage] = []
    private var observed: VoiceScene?
    private var source: pid_t?
    private var partial = ""
    private let talk = NSMenuItem()
    private let guide = NSMenuItem()
    private let act = NSMenuItem()
    private let problem = NSMenuItem()
    private weak var statusItem: NSStatusItem?
    var prepareUI: (() -> Void)?

    #if WIELD_TEST_HOOKS
    var fixture: VoiceFixture?

    func ignoresInput(_ event: NSEvent) -> Bool { watcher.ignores?(event) == true }
    #endif

    init(bar: VoiceBar, state: AppState, reader: ElementReader, listener: SpeechListener = SpeechListener()) {
        self.bar = bar
        self.state = state
        self.listener = listener
        self.desktop = VoiceDesktop(reader)
        super.init()
        watcher.ignores = { [weak self] event in
            guard let self else { return false }
            // Guide and finished results leave input to the user, even for queued events.
            if bar.session.phase == .guiding || bar.session.phase == .idle { return true }
            // Pointer travel must reach Finish, Review, approval and Undo. Even a move
            // over Wield interrupts an executing step.
            if event.type == .mouseMoved {
                switch bar.session.phase {
                case .listening, .awaitingHardwareApproval: return true
                case .speaking: return bar.session.mode == .guide
                default: return false
                }
            }
            if let window = event.window, window === bar.panel || window === statusItem?.button?.window { return true }
            return event.type == .flagsChanged && (bar.mic == .listening || bar.session.phase == .listening)
        }
        bar.onStop = { [weak self] in self?.interrupt() }
        bar.onChange = { [weak self] in self?.updateMenu() }
        bar.onMode = { [weak self] mode in self?.select(mode) }
        bar.onApproved = { [weak self] id in self?.approved(id) }
        bar.onUndo = { [weak self] in self?.undo() }
        listener.canBegin = { [weak self] in self?.readyToRecord == true }
        listener.onClose = { [weak self] in self?.bar.microphone(.off) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(frontChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    func install(in menu: NSMenu, item: NSStatusItem) {
        statusItem = item
        let submenu = NSMenu(title: "Voice")
        menu.addItem(withTitle: "Voice", action: nil, keyEquivalent: "").submenu = submenu
        for (item, action) in [(talk, #selector(toggle)), (guide, #selector(useGuide)), (act, #selector(useAct))] {
            item.target = self
            item.action = action
            submenu.addItem(item)
        }
        guide.title = "Guide"
        act.title = "Act with preview"
        submenu.addItem(problem)
        bar.install(in: submenu, button: item.button)
        state.voice.onShortcutChange = { [weak self] in self?.register() }
        updateMenu()
    }

    func register() {
        bar.stop()
        if let shortcut { HotKeyCenter.shared.unregister(shortcut) }
        shortcut = nil
        state.voice.error = nil
        guard let combo = state.voice.shortcut, state.voice.activation != .wakeWord else { return }
        do {
            shortcut = try listener.register(combo, mode: state.voice.activation) { [weak self] in self?.start() }
        } catch { state.voice.error = "Voice shortcut unavailable. Choose another in Settings." }
    }

    private func updateMenu() {
        talk.title = bar.mic == .listening ? "Finish Voice" : "Start Voice"
        guide.state = state.voice.mode == .guide ? .on : .off
        act.state = state.voice.mode == .act ? .on : .off
        problem.isHidden = problem.title.isEmpty
    }

    @objc private func useGuide() { select(.guide) }
    @objc private func useAct() { select(.act) }

    private func select(_ mode: VoiceControlMode) {
        guard bar.session.phase != .acting else { return }
        bar.stop()
        state.voice.mode = mode
        updateMenu()
    }

    @objc func toggle() {
        if bar.mic == .listening { listener.finishInput() } else { start() }
    }

    private var front: pid_t? {
        #if WIELD_TEST_HOOKS
        if let fixture {
            return SensitiveApps.contains(bundleIdentifier: fixture.bundleID, name: "Editor") ? nil : fixture.front
        }
        #endif
        guard Desktop.allowsLiveInput, let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier, !app.isTerminated,
              let id = app.bundleIdentifier, !id.isEmpty, let name = app.localizedName, !name.isEmpty,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }),
              !name.allSatisfy(\.isWhitespace), !SensitiveApps.contains(bundleIdentifier: id, name: name) else { return nil }
        return app.processIdentifier
    }

    private var denial: String? {
        #if WIELD_TEST_HOOKS
        if let fixture { return fixture.denial }
        #endif
        guard Permissions.microphoneStatus == .allowed else { return "Allow Microphone in Settings › Voice." }
        guard Permissions.speechRecognitionStatus == .allowed else { return "Allow Speech Recognition in Settings › Voice." }
        guard Permissions.accessibilityGranted else { return "Allow Accessibility in System Settings." }
        return nil
    }

    private var indicators: Bool {
        #if WIELD_TEST_HOOKS
        if let fixture { return fixture.indicators }
        #endif
        return statusItem?.isVisible == true && statusItem?.button?.window?.isVisible == true
            && statusItem?.button?.image != nil && bar.panel?.isVisible == true
    }

    private var readyToRecord: Bool {
        indicators && bar.mic == .listening && source != nil && source == front && denial == nil
    }

    @objc private func frontChanged() {
        if source != nil && front != source { bar.stop() }
    }

    func start() {
        let steering = bar.panel == nil || bar.session.phase == .idle ? [] : Array(messages.suffix(8))
        bar.stop()
        prepareUI?()
        problem.title = ""
        guard bar.start(mode: state.voice.mode) else {
            problem.title = "Voice unavailable. Free the Esc shortcut first."
            state.voice.error = problem.title
            updateMenu()
            return
        }
        guard let pid = front else { bar.fail("Voice is unavailable in this app."); return }
        if let denial { bar.fail(denial); return }
        messages = steering
        source = pid
        loop = TaskLoop(origin: .voiceWholeScreen)
        bar.microphone(.listening)
        bar.panel?.displayIfNeeded()
        statusItem?.button?.displayIfNeeded()
        guard readyToRecord else { bar.fail("Show Wield in the menu bar to use Voice."); return }
        watchInput()
        guard active else { return }
        monitor = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                await self?.checkTarget()
            }
        }
        listener.start(onText: { [weak self] text in
            guard let self else { return }
            if let control = RuleRouter().route(text), control == .control(.stop) || control == .control(.cancel) {
                bar.stop()
                return
            }
            partial = text
            bar.partial(text, rms: bar.level)
        }, onLevel: { [weak self] rms in
            guard let self else { return }
            bar.partial(partial, rms: rms)
        }, onEchoCancellation: { [weak self] enabled in
            self?.bar.echoWarning = !enabled
        }) { [weak self] result, failure in
            guard let self else { return }
            bar.microphone(.off)
            if let failure { bar.fail(failure.localizedDescription); return }
            guard case let .final(text) = result else { bar.fail("No final speech. Try again."); return }
            self.receive(text)
        }
    }

    func checkTarget() async {
        guard source != nil else { return }
        guard front == source, indicators, denial == nil else { bar.stop(); return }
        if let observed, !(await observed.current()), !Task.isCancelled,
           self.observed?.id == observed.id { bar.stop() }
    }

    private func interrupt() {
        permission?.revoke()
        permission = nil
        pending = nil
        source = nil
        observed = nil
        task?.cancel()
        monitor?.cancel()
        watcher.stop()
        listener.cancel()
        VoiceSpeaker.shared.stop()
        loop.stop()
        messages.removeAll()
        partial = ""
    }

    func physicalInput() {
        if bar.session.phase == .speaking {
            VoiceSpeaker.shared.stop()
            complete()
        } else {
            bar.stop()
        }
    }

    private func complete() {
        watcher.stop()
        bar.complete()
    }

    private func watchInput() {
        watcher.start(onInput: { [weak self] _ in self?.physicalInput() },
                      onKeysHidden: { [weak self] hidden in if hidden { self?.bar.stop() } })
    }

    private var active: Bool {
        !Task.isCancelled && source != nil && front == source && denial == nil && indicators
    }

    func receive(_ text: String) {
        let control = RuleRouter().route(text)
        if control == .control(.stop) || control == .control(.cancel) { bar.stop(); return }
        if control == .control(.pause) { bar.pause(); return }
        guard active, bar.session.phase == .listening, bar.mic == .off else { return }
        bar.route(text)
        guard [.planning, .guiding].contains(bar.session.phase) else { bar.stop(); return }
        let spoken = VoiceSpeaker.spokenText(text, limit: 4096)
        guard !spoken.isEmpty, text.unicodeScalars.count <= 4096 else { bar.fail("Try a shorter request."); return }
        messages.append(ChatMessage(role: .user, text: spoken))
        if bar.session.phase == .guiding { watcher.stop() }
        task = Task { await plan(spoken, local: true) }
    }

    private func scene(_ text: String, picture: Bool) async -> VoiceScene? {
        guard active else { return nil }
        #if WIELD_TEST_HOOKS
        if let fixture { return fixture.scene() }
        #endif
        return await desktop.scene(for: text, picture: picture)
    }

    private func answer(_ request: ChatRequest) async throws -> String {
        #if WIELD_TEST_HOOKS
        if let fixture { return fixture.reply }
        #endif
        let connection = try state.makeSelectedConnection()
        var result = ""
        for try await event in connection.reply(to: request) {
            try Task.checkCancellation()
            if case let .text(text) = event { result += text }
            if result.utf8.count > 65_536 { throw CancellationError() }
        }
        return result
    }

    private func plan(_ text: String, local: Bool) async {
        let guide = bar.session.mode == .guide
        if local && !guide, let scene = await scene(text, picture: false), active, scene.target.appPID == source,
           let step = scene.local(text) {
            await preview(step, scene: scene, finishes: true)
            return
        }
        guard let scene = await scene(text, picture: true), active, scene.target.appPID == source,
              let bounds = scene.target.frame, await scene.current(), active else {
            if !Task.isCancelled { bar.fail("Cannot read this window. Check Screen Recording access.") }
            return
        }
        observed = scene
        let request = guide ? ChatRequest(guide: scene.context, messages: messages)
            : ChatRequest(context: scene.context, messages: messages, allowsActions: true)
        do {
            let reply = try await answer(request)
            guard active, await scene.current(), active else { throw CancellationError() }
            if guide {
                let result = GuideReply(reply)
                bar.guide(result, index: 1, capture: bounds) { [weak self] in self?.active == true }
                speak(result.text)
                if bar.session.phase == .speaking { watchInput() }
                return
            }
            let scope = scene.context.actions
            let plan = try ActionReply.plan(in: reply, scope: scope, picture: scene.context.picture, origin: .voiceWholeScreen)
            if loop.phase == .thinking { loop.planArrived(plan, scope: scope) }
            let hint = GuideReply(ActionReply.visibleText(reply))
            guard let step = plan.steps.first else {
                bar.progress(hint.text.isEmpty ? "Done" : hint.text, index: max(1, loop.stepsTaken))
                speak(hint.text)
                if bar.session.phase != .speaking { complete() }
                return
            }
            // App changes require the user's exact installed/running app request.
            if text.lowercased().split(whereSeparator: \.isWhitespace).first == "close" {
                // Closing a dialog, tab or window must never become an application-level command.
                guard case .annotate = step else { throw CancellationError() }
            }
            switch step {
            case .openApp, .focusApp:
                guard step == scene.local(text) else { throw CancellationError() }
            case let .menu(path, _):
                guard scene.menus.filter({ $0.path == path }).count == 1 else { throw CancellationError() }
            default: break
            }
            messages.append(.init(role: .assistant, text: reply))
            await preview(step, scene: scene, finishes: plan.finishesTask, marks: hint.plan)
        } catch {
            if !Task.isCancelled { bar.fail("No safe response. Check your connection or try a more specific request.") }
        }
    }

    private func speak(_ text: String) {
        guard state.voice.spoken, !text.isEmpty else { return }
        // Each session creates a new panel. An old callback must not finish its replacement.
        let finished: @MainActor @Sendable () -> Void = { [weak self, weak panel = bar.panel] in
            guard let self, let panel, bar.panel === panel, bar.session.phase == .speaking else { return }
            complete()
        }
        #if WIELD_TEST_HOOKS
        if let fixture {
            if !fixture.voiceOver {
                fixture.speechFinished = finished
                fixture.spoken += 1
                bar.speaking()
            }
            return
        }
        #endif
        let voiceID = state.voice.voiceID
        if VoiceSpeaker.shared.speak(text, voiceID: voiceID.isEmpty ? nil : voiceID, finished: finished) {
            bar.speaking()
        }
    }

    private func preview(_ step: ActionStep, scene: VoiceScene, finishes: Bool, marks: AnnotationPlan? = nil) async {
        guard active, await scene.current(), active, let bounds = scene.target.frame else {
            if !Task.isCancelled { bar.stop() }
            return
        }
        let target = scene.target
        let verdict = loop.judge(step, target: target, reread: target, ownPID: ProcessInfo.processInfo.processIdentifier,
            pointedPID: source, markedByModel: false, heldShortcuts: HotKeyCenter.shared.heldChords)
        observed = scene
        if case let .annotate(plan) = step, verdict == .run, let panel = bar.panel {
            bar.progress("See the highlighted area.", index: loop.stepsTaken + 1)
            bar.marks.show(plan, capture: bounds, bar: panel, preview: false) { [weak self] in self?.active == true }
            complete()
            return
        }
        guard case let .ask(reason, nil) = verdict else { bar.fail("Cannot act on this target."); return }
        let effect: VoiceBar.Preview.Effect
        switch step {
        case .windowLayout(.restore): effect = .undo
        case .windowLayout: effect = .layout
        case .openApp: effect = .launch
        case .focusApp: effect = .focus
        case .menu: effect = .menu
        case .key: effect = .shortcut
        case .scroll: effect = .scroll
        default: bar.fail("Unsupported step."); return
        }
        let wording = step.wording(controls: [], appName: target.appName, replacing: nil, target: target)
        let expiry = ContinuousClock.now + .seconds(30)
        bar.progress(wording, index: loop.stepsTaken + 1)
        bar.requestApproval(.init(app: target.appName, change: wording + "\n" + reason, effect: effect, expires: expiry))
        guard let id = bar.session.pendingApproval, let panel = bar.panel else { bar.stop(); return }
        pending = Pending(id: id, step: step, scene: scene, expires: expiry, finishes: finishes)
        if let marks {
            bar.marks.show(marks, capture: bounds, bar: panel, preview: true) { [weak self] in self?.pending?.id == id }
        }
    }

    /// Called synchronously by VoiceBar only after verification of the displayed button's down event.
    private func approved(_ id: VoiceSessionState.ApprovalID) {
        guard let item = pending, item.id == id, item.expires > .now, bar.session.phase == .acting,
              bar.session.mode == .act, active else { return }
        pending = nil
        bar.returnToApp()
        bar.marks.clear()
        watchInput()
        guard active else { return }
        task = Task { [self] in
            let target = item.scene.target
            guard await item.scene.current(), active, item.expires > .now,
                  loop.approve(reread: target) == item.step else {
                if !Task.isCancelled { bar.stop() }
                return
            }
            let permit = VoiceAuthorization(item.step, pid: target.appPID, expires: item.expires)
            permission = permit
            observed = nil
            loop.stepTaken(item.step, target: target)
            let success = try? await item.scene.execute(item.step, permit)
            permit.revoke()
            guard !Task.isCancelled else { return }
            permission = nil
            // Successful activation can change the foreground PID before the notification.
            // Never carry a request or its authorization into another application.
            if success == true {
                switch item.step {
                case .openApp, .focusApp: bar.stop(); return
                default: break
                }
            }
            guard success == true, active else { bar.fail("The target changed or the step failed."); return }
            loop.batchEnded(finishesTask: item.finishes, failure: nil, lookBlocker: nil)
            if loop.phase == .looking {
                loop.looked()
                messages.append(.init(role: .user, text: "Step \(loop.stepsTaken) completed. Check the fresh window before continuing."))
                await plan("", local: false)
                return
            }
            bar.progress(loop.status, index: loop.stepsTaken)
            if case .windowLayout(let intent) = item.step, intent != .restore,
               let after = await scene("", picture: false), active, after.target.appPID == source {
                observed = after
                bar.offerUndo { [weak self] in
                    guard self?.active == true else { return nil }
                    return .init(app: target.appName, change: "Restore window", effect: .undo, expires: .now + .seconds(30))
                }
            }
            if active { complete() }
        }
    }

    private func undo() {
        guard active, bar.session.phase == .idle, bar.undoPreview != nil, let observed, pending == nil else { return }
        bar.beginUndo()
        watchInput()
        guard active, bar.session.phase == .planning else { return }
        loop = TaskLoop(origin: .voiceWholeScreen)
        task = Task { await preview(.windowLayout(.restore), scene: observed, finishes: true) }
    }
}
