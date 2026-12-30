import AppKit
import WieldCore

extension VoiceControlCoordinator {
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

    func updateMenu() {
        talk.title = bar.mic == .listening ? "Finish Voice" : "Start Voice"
        guide.state = state.voice.mode == .guide ? .on : .off
        act.state = state.voice.mode == .act ? .on : .off
        problem.isHidden = problem.title.isEmpty
    }

    @objc private func useGuide() { select(.guide) }
    @objc private func useAct() { select(.act) }

    func select(_ mode: VoiceControlMode) {
        guard bar.session.phase != .acting else { return }
        bar.stop()
        state.voice.mode = mode
        updateMenu()
    }

    @objc func toggle() {
        if bar.mic == .listening { listener.finishInput() } else { start() }
    }

    func speak(_ text: String) {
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
}
