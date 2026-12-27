#if WIELD_TEST_HOOKS
import SwiftUI
import WieldCore

@MainActor
enum VoiceUIProbe {
    // Render only the fixture view's drawing commands. Never read screen pixels.
    private static func picture(_ view: NSView, _ name: String) throws -> Data {
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds),
              let directory = Profile.verifyDirectory else { throw ControlError("No bitmap") }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw ControlError("No PNG") }
        try data.write(to: directory.appendingPathComponent(name + ".png"))
        return data
    }

    static func run(settings: Bool) async throws -> [String: Bool] {
        guard Headless.isOn, let screen = NSScreen.main else { throw ControlError("No screen") }
        if settings { return try await preferences() }
        var results: [String: Bool] = [:]
        var activated = NSApp.isActive
        let observer = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                               object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { activated = true }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        let bar = VoiceBar()
        var announcements: [String] = []
        bar.announce = { announcements.append($0) }
        let menu = NSMenu()
        bar.install(in: menu, button: nil)
        results["idle"] = bar.panel == nil && !SpeechListener.busy && menu.items.allSatisfy(\.isHidden)
        guard bar.start(), let panel = bar.panel, let content = panel.contentView else { return results }
        defer { bar.stop() }
        results["passive"] = !panel.canBecomeMain && !panel.canBecomeKey && !panel.isKeyWindow
            && panel.styleMask.contains(.nonactivatingPanel) && panel.frame.width == 400
            && panel.frame.minY == screen.visibleFrame.minY + 16
        bar.microphone(.listening)
        let start = ContinuousClock.now
        bar.partial("audio-fixture", rms: 0.25, now: start)
        bar.partial("How do I export this document?", rms: 1, now: start + .milliseconds(90))
        results["partial"] = bar.transcript == "How do I export this document?" && bar.level == 0.25
        results["menu"] = menu.items.first?.title == "Guide · Listening"
        results["announce"] = announcements == ["Listening"]
        try await Task.sleep(for: .milliseconds(120))
        _ = try picture(content, "listening")
        let reduced = NSHostingView(rootView: VoiceBarView(bar: bar, simulateReducedMotion: true))
        panel.contentView = reduced
        try await Task.sleep(for: .milliseconds(60))
        let before = try picture(reduced, "static-low")
        bar.partial("How do I export this document?", rms: 1, now: start + .milliseconds(120))
        try await Task.sleep(for: .milliseconds(60))
        let after = try picture(reduced, "static-high")
        results["motion"] = bar.level == 1 && before == after
        bar.route("Show me how to export")
        bar.progress("Choose Export in the File menu.", index: 1, total: 2)
        bar.progress("Choose Export in the File menu.", index: 1, total: 2)
        results["announce"] = results["announce"] == true && announcements.count == 2
        results["menu"] = results["menu"] == true && menu.items.first?.title == "Guide · Mic off"
        let capture = ScreenGeometry.flipped(screen.frame, primaryScreenHeight: Probe.primaryScreenHeight)
        let json = """
            {"ttl":1,"annotations":[{"kind":"highlight","rect":[0.35,0.4,0.18,0.06]},
            {"kind":"callout","point":[0.4,0.43],"label":"Choose Export"},
            {"kind":"arrow","from":[0.65,0.3],"to":[0.53,0.4]}]}
            """
        guard let plan = AnnotationPlan.parse(json) else { return results }
        bar.marks.show(plan, capture: capture, bar: panel, preview: false) { false }
        results["unsafe"] = bar.marks.windows.isEmpty
        let reply = GuideReply("Choose Export in the File menu. <wield_annotations>" + json + "</wield_annotations>")
        bar.guide(reply, index: 1, capture: capture) { true }
        guard let overlay = bar.marks.windows.first, let canvas = overlay.contentView else { return results }
        results["transparent"] = overlay.ignoresMouseEvents && !overlay.canBecomeKey && !overlay.canBecomeMain
            && canvas.hitTest(CGPoint(x: 10, y: 10)) == nil && !canvas.isAccessibilityElement()
            && !overlay.isAccessibilityElement() && !overlay.hasShadow
        overlay.appearance = NSAppearance(named: .aqua)
        let light = try picture(canvas, "marks-light")
        overlay.appearance = NSAppearance(named: .darkAqua)
        let dark = try picture(canvas, "marks-dark")
        results["appearance"] = light != dark && !OwnWindows.isPointable(ownerPID: 1, ownPID: 1, layer: overlay.level.rawValue)
            && !OwnWindows.isPointable(ownerPID: 1, ownPID: 1, layer: panel.level.rawValue)
        try await Task.sleep(for: .milliseconds(1100))
        results["expiry"] = bar.marks.windows.isEmpty && !overlay.isVisible
        bar.review()
        let reviewing = panel.canBecomeKey
        bar.returnToApp()
        results["review"] = reviewing && !panel.canBecomeKey && !panel.isKeyWindow
        bar.marks.show(plan, capture: capture, bar: panel, preview: true) { true }
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        results["drift"] = bar.marks.windows.isEmpty && bar.panel == nil
        guard bar.start(mode: .act) else { return results }
        var approvals = 0
        bar.onApproved = { _ in approvals += 1 }
        let preview = VoiceBar.Preview(app: "TextEdit · Draft", change: "Replace Friday with Monday.",
                                       effect: .replacement, expires: .now + .seconds(10))
        func prepare() {
            bar.route("Replace Friday with Monday")
            bar.progress("Replace Friday with Monday", index: 1, total: 2)
            bar.requestApproval(preview)
        }
        prepare()
        guard let first = bar.session.pendingApproval else { return results }
        bar.switchMode(.guide)
        results["mode"] = bar.session.mode == .guide && bar.session.pendingApproval == nil && bar.transcript.isEmpty
        guard bar.start(mode: .act), let current = bar.panel else { return results }
        prepare()
        guard let second = bar.session.pendingApproval, let review = current.contentView else { return results }
        try await Task.sleep(for: .milliseconds(100))
        _ = try picture(review, "approval")
        bar.verifyConsumption(first)
        guard let down = NSEvent.mouseEvent(with: .leftMouseDown, location: .zero, modifierFlags: [],
                                             timestamp: 2, windowNumber: current.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1) else { return results }
        bar.approve(second, event: down, shown: 3)
        bar.approve(second, event: down, shown: 1)
        results["approval"] = approvals == 0 && bar.session.pendingApproval == second
        bar.verifyConsumption(second)
        bar.verifyConsumption(second)
        results["consume"] = approvals == 1 && bar.session.phase == .acting
        bar.offerUndo { nil }
        bar.reviewUndo()
        let refused = bar.undoPreview == nil && bar.session.phase == .acting
        bar.offerUndo { VoiceBar.Preview(app: "TextEdit", change: "Restore Friday", effect: .undo,
                                        expires: .now + .seconds(10)) }
        bar.reviewUndo()
        results["undo"] = refused && bar.preview?.effect == .undo && approvals == 1
        guard let third = bar.session.pendingApproval else { return results }
        bar.pause()
        bar.verifyConsumption(third)
        results["pause"] = bar.session.pendingApproval == nil && approvals == 1 && bar.undoPreview == nil
        if bar.start(mode: .act) {
            bar.route("Click")
            bar.requestApproval(.init(app: "TextEdit", change: "Click", effect: .click, expires: .now + .milliseconds(60)))
            let armed = bar.session.pendingApproval != nil
            try await Task.sleep(for: .milliseconds(140))
            results["expired"] = armed && bar.session.phase == .paused && bar.preview == nil
        }
        results["focus"] = !activated && !NSApp.isActive && !current.isKeyWindow && Headless.windowsInView.isEmpty
        return results
    }

    private static func preferences() async throws -> [String: Bool] {
        var results: [String: Bool] = [:]
        let suite = "voice-verification-" + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { return results }
        defer { defaults.removePersistentDomain(forName: suite) }
        let voice = VoicePreferences(defaults: defaults)
        let app = AppState(voice: voice)
        results["defaults"] = voice.activation == .holdToTalk && voice.mode == .guide && voice.shortcut == nil
            && !voice.spoken && !SpeechListener.busy
        let valid = KeyCombo(keyCode: 9, carbonModifiers: KeyCombo.standard.carbonModifiers, display: "⌃⌥V")
        app.setVoiceShortcut(valid)
        results["reserved"] = [KeyCombo.escape, app.hotKey, app.askHotKey].allSatisfy { key in
            app.setVoiceShortcut(key)
            return voice.shortcut == valid && voice.error != nil
        }
        voice.record(.standard, excluding: []) { throw HotKeyError(combo: $0, status: -1) }
        results["conflict"] = voice.shortcut == valid && voice.error != nil
        app.setVoiceShortcut(nil)
        voice.activation = .toggle
        voice.mode = .act
        voice.spoken = true
        let loaded = VoicePreferences(defaults: defaults)
        results["persist"] = loaded.activation == .toggle && loaded.mode == .act && loaded.spoken
            && loaded.shortcut == nil && !SpeechListener.busy
        voice.activation = .holdToTalk
        voice.mode = .guide
        voice.spoken = false
        results["permission"] = Permissions.VoiceStatus.allCases.count == 4
            && Permissions.VoicePermission.microphone.pane.hasSuffix("Privacy_Microphone")
            && Permissions.VoicePermission.speech.pane.hasSuffix("Privacy_SpeechRecognition")
        results["privacy"] = !VoiceSettings.privacy(false).contains("transcribed")
            && VoiceSettings.privacy(true).contains("transcribed on this Mac")
        let window = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 540, height: 560),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let view = NSHostingView(rootView: VoiceSettings(appState: app))
        window.contentView = view
        Desktop.show(window)
        defer { window.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(150))
        _ = try picture(view, "voice-settings")
        results["form"] = view.bounds.width == 540 && view.bounds.height == 560
            && !NSApp.isActive && !window.isKeyWindow && Headless.windowsInView.isEmpty
        let rows = NSHostingView(rootView: Form {
            ForEach(Permissions.VoiceStatus.allCases, id: \.self) { status in
                VoicePermissionRow(permission: .microphone, status: status)
            }
        }.formStyle(.grouped))
        window.contentView = rows
        try await Task.sleep(for: .milliseconds(80))
        _ = try picture(rows, "permission-states")
        return results
    }
}
#endif
