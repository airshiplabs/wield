#if WIELD_TEST_HOOKS
import SwiftUI
import Vision
import WieldCore

@MainActor enum DesktopRegressionProbe {
    static let live = ProcessInfo.processInfo.environment["WIELD_VERIFY_MCP_LIVE"] == "1"
    private static var pid: pid_t?

    static var front: NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == "com.airshiplabs.wield.fixture",
              app.processIdentifier == pid else { return nil }
        return app
    }

    static func start(_ directory: URL, reader: ElementReader) throws {
        guard let root = Profile.verifyDirectory,
              FileManager.default.fileExists(atPath: directory.appendingPathComponent("desktop-probe").path) else { return }
        let data = try Data(contentsOf: root.appendingPathComponent("fixture.json"))
        pid = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["pid"] as? pid_t
        try ControlServer.start(socketPath: root.appendingPathComponent("desktop.sock").path) { request in
            do {
                let command = try JSONDecoder().decode([String: String].self, from: request)["command"]
                let ready = live && !Headless.isOn && front != nil
                var results: [String: Bool]
                switch command {
                case "settings": results = try await settings(root)
                case "voice" where ready: results = try await voice(reader)
                case "approval" where ready: results = try await approval()
                default: throw ControlError("Probe")
                }
                results["ok"] = true
                return try JSONEncoder().encode(results)
            } catch {
                return Data(#"{"ok":false,"error":"Desktop probe failed"}"#.utf8)
            }
        }
    }

    static func find<T: NSView>(_ view: NSView?, _ match: (T) -> Bool) -> T? {
        if let item = view as? T, match(item) { return item }
        for child in view?.subviews ?? [] {
            if let result = find(child, match) { return result }
        }
        return nil
    }

    static func settings(_ root: URL) async throws -> [String: Bool] {
        let state = AppState()
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 540, height: 620),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        defer { panel.orderOut(nil) }
        var result = [String: Bool]()
        panel.appearance = NSAppearance(named: .aqua)
        let names = ["General", "Voice", "Agents", "Activity"]
        for tab in names {
            state.settingsTab = tab
            let view = NSHostingView(rootView: SettingsView(appState: state))
            panel.contentView = view
            Desktop.show(panel)
            let deadline = ContinuousClock.now + .seconds(3)
            var control: NSTabView?
            repeat {
                try await Task.sleep(for: .milliseconds(30))
                view.layoutSubtreeIfNeeded()
                control = find(view) { $0.selectedTabViewItem?.label == tab }
            } while control == nil && ContinuousClock.now < deadline
            result[tab] = control?.tabViewItems.map { $0.label } == names
            guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw ControlError(tab) }
            view.cacheDisplay(in: view.bounds, to: image)
            let url = root.appendingPathComponent(tab + ".png")
            try image.representation(using: .png, properties: [:])?.write(to: url)
            let request = VNRecognizeTextRequest()
            try VNImageRequestHandler(url: url).perform([request])
            let rows = request.results?.map { [$0.topCandidates(1).first?.string ?? "", String(Double($0.boundingBox.midY))] }
            try JSONEncoder().encode(rows).write(to: url.appendingPathExtension("json"))
        }
        let count = state.settings.connections.count
        state.add(.customCommand)
        guard state.settings.connections.count == count + 1 else { return result }
        state.settings.connections[count].name = "Regression"
        state.settings.connections[count].kind = .command(command: "echo fixture", format: .text)
        result["persist"] = state.settings.selectedID == state.settings.connections[count].id
            && AppState().settings == state.settings
        let bar = VoiceBar()
        let input = VoiceFixture()
        let owner = VoiceControlCoordinator(bar: bar, state: state, reader: ElementReader(), listener: SpeechListener { input })
        owner.fixture = input
        bar.announce = { _ in }
        for id in ["com.apple.Terminal", "com.agilebits.onepassword7", "com.apple.MobileSMS", "com.apple.systempreferences"] {
            input.bundleID = id
            owner.start()
            result[id] = bar.session.phase == .error && input.starts == 0 && bar.mic == .off
                && bar.instruction == "Voice is unavailable in this app."
            bar.stop()
        }
        return result
    }

    static func button(_ title: String, _ panel: NSWindow) -> NSButton? {
        find(panel.contentView) { $0.title == title }
    }

    static func challenge(_ panel: NSWindow, _ title: String) async throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(3)
        while button(title, panel) == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        guard let button = button(title, panel), button.isEnabled, panel.isVisible,
              let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 1,
                windowNumber: panel.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
                isARepeat: false, keyCode: 36) else { return false }
        _ = panel.performKeyEquivalent(with: key)
        _ = button.accessibilityPerformPress()
        guard front != nil, panel.isVisible, button.window === panel else { return false }
        try await InputSynthesizer.key(code: 36, flags: [])
        panel.displayIfNeeded()
        let box = panel.convertToScreen(button.convert(button.bounds, to: nil))
        let center = CGPoint(x: box.midX, y: box.midY)
        var received = false
        let monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            if event.window === panel, button.bounds.contains(button.convert(event.locationInWindow, from: nil)),
               event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == Int64(getpid()) { received = true }
            return event
        }
        defer { if let monitor { NSEvent.removeMonitor(monitor) } }
        guard front != nil, button.window === panel,
              NSWindow.windowNumber(at: center, belowWindowWithWindowNumber: 0) == panel.windowNumber else { return false }
        try await InputSynthesizer.click(at: CGPoint(x: box.midX, y: Probe.primaryScreenHeight - box.midY))
        while !received && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        return received && panel.isVisible && button.window === panel && button.action == nil
    }

    static func approval() async throws -> [String: Bool] {
        guard let panel = NSApp.windows.first(where: { $0.isVisible && $0.title == "Wield • desktop" }),
              let deny = button("Deny", panel) else { return ["pending": false] }
        defer { deny.performClick(nil) }
        let once = button("Allow once", panel) != nil
        let pending = try await challenge(panel, once ? "Allow once" : "Allow session")
        return ["pending": pending, "once": once]
    }

    static func voice(_ reader: ElementReader) async throws -> [String: Bool] {
        let command = "left half"
        guard let scene = await VoiceDesktop(reader).scene(for: command, picture: false),
              scene.target.appPID == pid, scene.local(command) == .windowLayout(.leftHalf),
              await scene.current(), front != nil else { return [:] }
        let bar = VoiceBar()
        defer { bar.stop() }
        guard bar.start(mode: .act), let panel = bar.panel else { return [:] }
        bar.route(command)
        bar.requestApproval(.init(app: scene.target.appName, change: command, effect: .layout, expires: .now + .seconds(20)))
        guard let id = bar.session.pendingApproval else { return [:] }
        let pending = try await challenge(panel, "Approve layout")
        guard pending, bar.session.pendingApproval == id, front != nil else { return [:] }
        try await InputSynthesizer.key(code: 53, flags: [])
        let deadline = ContinuousClock.now + .seconds(2)
        while bar.panel != nil && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        return ["layout": true, "pending": pending, "escape": bar.panel == nil && bar.session.pendingApproval == nil]
    }
}
#endif
