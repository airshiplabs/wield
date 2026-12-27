#if WIELD_TEST_HOOKS
import AppKit
import WieldCore

/// No live desktop, speech service or model. Count effects only after the coordinator grants permission.
@MainActor
final class VoiceFixture: SpeechTranscribing {
    var isRunning = false
    let needsRollover = false
    var report: SpeechReport?
    var starts = 0
    var bundleID = "com.example.Editor"
    var front: pid_t? = 777777
    var denial: String?
    var indicators = true
    var current = true
    var reply = ""
    var spoken = 0
    var speechFinished: (@MainActor () -> Void)?
    var voiceOver = false
    var effects: [ActionStep] = []

    func start(_ report: @escaping SpeechReport) throws -> Bool {
        self.report = report
        starts += 1
        isRunning = true
        return true
    }
    func finishInput() { isRunning = false }
    func cancel() { isRunning = false }

    func scene() -> VoiceScene? {
        guard let pid = front, !Desktop.allowsLiveInput else { return nil }
        let id = "com.example.Editor"
        let target = StepTarget(appPID: pid, appName: "Editor", bundleIdentifier: id, kind: nil, label: nil,
                                isSecure: false, takesText: false, frame: CGRect(x: 30, y: 40, width: 500, height: 320),
                                place: .native)
        let menu = ["Delete", "Quit"].map { ClosedMenuReader.Entry(path: ["File", $0], command: .init(title: $0)) }
        return VoiceScene(target: target, context: .init(appName: "Editor"), menus: menu, apps: [
            .init(name: "Atlas", bundleID: "com.example.Atlas", isRunning: false),
            .init(name: "Compass", bundleID: "com.example.Compass", isRunning: true),
        ], titles: [],
                          current: { self.current && self.front == pid }) { step, permission in
            guard self.current, permission.permits(step, pid: pid) else { return false }
            self.effects.append(step)
            switch step {
            case .openApp, .focusApp: self.front = 777778
            default: break
            }
            return true
        }
    }
}

@MainActor
enum VoiceIntegrationProbe {
    private struct TestClick: EventSourceProviding {
        var processID: Int64? = 0
        let isHardwareSource = true
        let isDownInSession = true
        let isDownOnDevice = true
    }

    static func run() async throws -> [String: Bool] {
        guard Headless.isOn else { return [:] }
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let voice = VoicePreferences(defaults: defaults)
        let bar = VoiceBar()
        let menu = NSMenu()
        bar.install(in: menu, button: nil)
        bar.announce = { _ in }
        let input = VoiceFixture()
        let listener = SpeechListener { input }
        let owner = VoiceControlCoordinator(bar: bar, state: AppState(voice: voice), reader: ElementReader(), listener: listener)
        owner.fixture = input
        SystemSleepLockObserver.shared.onInterrupt = { bar.stop() }
        defer { bar.stop(); SystemSleepLockObserver.shared.onInterrupt = nil }
        var results: [String: Bool] = [:]

        func until(_ condition: () -> Bool) async throws {
            let deadline = ContinuousClock.now + .seconds(1)
            while !condition() && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
        }
        func start() async throws {
            owner.start()
            try await until { input.isRunning }
        }
        func say(_ text: String) async throws {
            try await start()
            owner.toggle()
            input.report?(.final(text))
            try await until { bar.preview != nil || !bar.instruction.isEmpty }
        }
        func click(_ id: VoiceSessionState.ApprovalID) {
            if HardwareClickGate.accepts(TestClick()) { bar.verifyConsumption(id) }
        }
        func approvalButton(_ view: NSView) -> NSButton? {
            if let button = view as? NSButton, button.title.hasPrefix("Approve ") { return button }
            for child in view.subviews {
                if let button = approvalButton(child) { return button }
            }
            return nil
        }

        func outside(_ type: NSEvent.EventType) throws -> NSEvent {
            guard let event = NSEvent.mouseEvent(with: type, location: .zero, modifierFlags: [],
                timestamp: 1, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)
            else { throw ControlError("No pointer event") }
            return event
        }
        let move = try outside(.mouseMoved)
        let drag = try outside(.leftMouseDragged)
        let press = try outside(.leftMouseDown)
        guard let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 1,
            windowNumber: 0, context: nil, characters: "a", charactersIgnoringModifiers: "a",
            isARepeat: false, keyCode: 0) else { return results }
        func passive() -> Bool { [move, press, key].allSatisfy { owner.ignoresInput($0) } }
        results["voice_idle"] = voice.mode == .guide && bar.panel == nil && input.starts == 0 && !SpeechListener.busy
        let longWord = String(repeating: "界", count: 120) + "終"
        let ending = VoiceBarView.suffix(longWord, width: 160)
        results["unbroken"] = ending.hasPrefix("…") && ending.hasSuffix("終") && longWord.hasSuffix(ending.dropFirst())
        let hold = try listener.register(.standard) { owner.start() }
        func talk(_ down: Bool) throws {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(KeyCombo.standard.keyCode), keyDown: down)
            else { throw ControlError("No key event") }
            event.flags = down ? [.maskControl, .maskAlternate] : []
            try Headless.deliver(event)
        }
        try talk(true)
        try talk(true)
        try await until { input.isRunning }
        input.report?(.partial("audio-fixture"))
        input.report?(.partial("Show Export"))
        results["finishTravel"] = owner.ignoresInput(move) && !owner.ignoresInput(drag) && !owner.ignoresInput(press)
        let open = bar.transcript == "Show Export" && bar.mic == .listening && input.isRunning
        try talk(false)
        HotKeyCenter.shared.unregister(hold)
        results["voice_listening"] = input.starts == 1 && open && bar.mic == .off && !input.isRunning && !NSApp.isActive
        input.reply = #"Select Export. <wield_annotations>{"ttl":5,"annotations":[{"kind":"badge","point":[0.2,0.4],"label":"Export"}]}</wield_annotations>"#
        voice.spoken = true
        input.report?(.final("Show Export"))
        try await until { !bar.marks.windows.isEmpty }
        results["voice_guiding"] = input.effects.isEmpty && bar.marks.windows.first?.ignoresMouseEvents == true
            && bar.marks.windows.first?.contentView?.hitTest(.zero) == nil && !NSApp.isActive
        let spoke = input.spoken == 1 && bar.session.phase == .speaking
        let oldCompletion = input.speechFinished
        owner.receive("Stop…")
        let cleared = bar.marks.windows.isEmpty && bar.panel == nil
        try await say("Show Export")
        oldCompletion?()
        let stillSpeaking = bar.session.phase == .speaking && bar.canPause
        input.speechFinished?()
        results["naturalFinish"] = oldCompletion != nil && stillSpeaking && !bar.canPause
            && bar.session.phase == .idle && !bar.marks.windows.isEmpty
            && menu.item(withTitle: "Pause")?.isHidden == true
        let beforeVoiceOver = input.spoken
        input.voiceOver = true
        try await say("Show Export")
        results["reviewTravel"] = owner.ignoresInput(move)
        results["guideInput"] = passive() && bar.session.phase == .guiding
        results["voice_speaking"] = spoke && cleared && beforeVoiceOver == 2 && input.spoken == beforeVoiceOver
            && bar.session.phase == .guiding
        voice.mode = .act
        voice.spoken = false
        input.reply = #"<wield_actions>[{"action":"menu","appBundleID":"com.example.Editor","path":["File","Quit"]}]</wield_actions>"#
        try await say("close the dialog")
        results["voice_routing"] = bar.preview == nil && bar.session.phase == .error && input.effects.isEmpty
        input.reply = "No changes."
        try await say("Check this")
        results["voice_planning"] = bar.preview == nil && input.effects.isEmpty && bar.instruction == "No changes."
        input.reply = #"<wield_actions>[{"action":"annotate","plan":{"ttl":5,"annotations":[{"kind":"badge","point":[0.2,0.3],"label":"A"}]}}]</wield_actions>"#
        try await say("Highlight this")
        results["annotationInput"] = passive() && !bar.marks.windows.isEmpty && input.effects.isEmpty
        try await say("menu delete")
        guard let first = bar.session.pendingApproval else { return results }
        bar.pause()
        click(first)
        let paused = bar.session.phase == .paused && input.effects.isEmpty
        try await say("menu delete")
        guard let id = bar.session.pendingApproval, let panel = bar.panel, let content = panel.contentView else { return results }
        click(first)
        results["voice_paused"] = paused && first != id && bar.session.pendingApproval == id
        try await until { approvalButton(content) != nil }
        guard let button = approvalButton(content) else { return results }
        for text in ["yes", "approve", "confirm", "do it"] { owner.receive(text) }
        for key in ["\r", " "] {
            if let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 1,
                windowNumber: panel.windowNumber, context: nil, characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: key == " " ? 49 : 36) { _ = button.performKeyEquivalent(with: event) }
        }
        _ = button.accessibilityPerformPress()
        guard let down = NSEvent.mouseEvent(with: .leftMouseDown, location: .zero, modifierFlags: [],
            timestamp: 2, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
        else { return results }
        bar.approve(id, event: down, shown: 3)
        bar.approve(id, event: down, shown: 1)
        results["voice_awaitingHardwareApproval"] = bar.session.pendingApproval == id && input.effects.isEmpty
            && button.action == nil && !HardwareClickGate.accepts(TestClick(processID: 10))
        results["approvalInput"] = owner.ignoresInput(move) && !owner.ignoresInput(press)
            && !owner.ignoresInput(drag) && !owner.ignoresInput(key)
        click(id)
        click(id)
        try await until { !input.effects.isEmpty }
        results["voice_acting"] = input.effects == [.menu(path: ["File", "Delete"], appBundleID: "com.example.Editor")]
        try await until { bar.session.phase == .idle }
        results["doneInput"] = passive() && bar.session.phase == .idle && bar.panel != nil
        try await say("left half")
        guard let tile = bar.session.pendingApproval else { return results }
        click(tile)
        try await until { bar.undoPreview != nil }
        let done = bar.instruction
        bar.pause()
        results["pauseDone"] = bar.instruction == done && !bar.canPause && bar.undoPreview != nil
            && menu.item(withTitle: "Pause")?.isHidden == true
        bar.reviewUndo()
        try await until { bar.session.pendingApproval != nil }
        guard let undo = bar.session.pendingApproval else { return results }
        let fresh = tile != undo && input.effects.count == 2
        click(undo)
        try await until { input.effects.count == 3 }
        results["voice_complete"] = fresh && input.effects.suffix(2) == [.windowLayout(.leftHalf), .windowLayout(.restore)]
        try await say("left half")
        guard let drift = bar.session.pendingApproval else { return results }
        input.current = false
        click(drift)
        try await until { bar.panel == nil }
        let refused = bar.session.pendingApproval == nil && input.effects.count == 3 && bar.panel == nil
        input.current = true
        try await say("right half")
        guard let right = bar.session.pendingApproval else { return results }
        click(right)
        try await until { bar.undoPreview != nil }
        input.current = false
        await owner.checkTarget()
        results["drift"] = refused && bar.undoPreview == nil && bar.panel == nil && input.effects.count == 4
        input.current = true
        var halted = true
        for signal in 0...5 {
            try await start()
            let late = input.report
            switch signal {
            case 0: input.report?(.partial("stop"))
            case 1: owner.receive("cancel")
            case 2: owner.physicalInput()
            case 3: SystemSleepLockObserver.shared.interrupt()
            case 4: NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
            default:
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: true) else { return results }
                try Headless.deliver(event)
            }
            late?(.final("menu delete"))
            halted = halted && !SpeechListener.busy && !input.isRunning && bar.panel == nil && bar.session.pendingApproval == nil
        }
        results["voice_barge_in"] = halted && input.effects.count == 4
        input.reply = #"<wield_actions>[{"action":"windowLayout","layout":"fill"}]</wield_actions>"#
        try await say("Arrange this workspace")
        guard let fill = bar.session.pendingApproval else { return results }
        input.reply = #"<wield_actions>[{"action":"windowLayout","layout":"center"},{"action":"done"}]</wield_actions>"#
        click(fill)
        try await until { bar.session.pendingApproval != nil }
        guard let center = bar.session.pendingApproval else { return results }
        click(fill)
        let separate = fill != center && bar.session.pendingApproval == center && input.effects.count == 5
        click(center)
        let interrupts = [move, press, drag, key].allSatisfy { !owner.ignoresInput($0) }
        if interrupts { owner.physicalInput() }
        results["actingTravel"] = interrupts && bar.panel == nil
        await Task.yield()
        results["nextStep"] = separate && bar.panel == nil && input.effects.count == 5
        var switched = true
        for command in ["open Atlas", "focus Compass"] {
            try await say(command)
            guard let approval = bar.session.pendingApproval else { return results }
            click(approval)
            try await until { bar.panel == nil || bar.session.phase == .error }
            switched = switched && input.front == 777778 && bar.panel == nil && bar.session.phase == .idle
            input.front = 777777
        }
        results["switchApp"] = switched && input.effects.count == 7 && input.effects.suffix(2) == [
            .openApp(bundleID: "com.example.Atlas", name: "Atlas"),
            .focusApp(bundleID: "com.example.Compass", name: "Compass"),
        ]
        let starts = input.starts
        input.bundleID = "com.apple.mail"
        owner.start()
        results["voice_error"] = bar.session.phase == .error && input.starts == starts && !input.isRunning
        let reason = bar.instruction
        bar.pause()
        results["pauseError"] = !reason.isEmpty && bar.instruction == reason && !bar.canPause
            && menu.item(withTitle: "Pause")?.isHidden == true
        input.bundleID = "com.example.Editor"
        var denied = true
        for reason in ["Denied", "Restricted"] {
            input.denial = reason
            owner.start()
            denied = denied && bar.instruction == reason && input.starts == starts
        }
        input.denial = nil
        try await start()
        input.denial = "Revoked"
        await owner.checkTarget()
        results["voice_permission_missing"] = denied && !input.isRunning && bar.panel == nil && input.starts == starts + 1
        input.denial = nil
        try await start()
        input.indicators = false
        await owner.checkTarget()
        results["indicators"] = !input.isRunning && bar.mic == .off && !NSApp.isActive
        return results
    }
}
#endif
