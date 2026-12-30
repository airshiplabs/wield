#if WIELD_TEST_HOOKS
import AppKit
import WieldCore

extension AppDelegate.TestHooks {
    func controlReply(to request: Data) async -> Data {
        var reply: [String: Any]
        do {
            guard let command = try JSONSerialization.jsonObject(with: request) as? [String: Any] else {
                throw ControlError("the request is not a JSON object")
            }
            reply = try await run(command)
            reply["ok"] = true
        } catch {
            reply = ["ok": false, "error": error.localizedDescription]
        }
        do {
            return try JSONSerialization.data(withJSONObject: reply, options: [.sortedKeys])
        } catch {
            return Data(#"{"ok":false,"error":"the reply could not be encoded as JSON"}"#.utf8)
        }
    }

    private func run(_ command: [String: Any]) async throws -> [String: Any] {
        func number(_ name: String) throws -> Double {
            guard let value = command[name] as? Double else { throw ControlError("missing number \"\(name)\"") }
            return value
        }
        func text(_ name: String) throws -> String {
            guard let value = command[name] as? String else { throw ControlError("missing string \"\(name)\"") }
            return value
        }
        func point(_ x: String, _ y: String) throws -> CGPoint {
            CGPoint(x: try number(x), y: try number(y))
        }

        let name = try text("command")
        if name.hasPrefix("agents-") { return try agents.run(name, command) }
        switch name {
        case "verify-activity-keyboard":
            return try await ActivityKeyboardProbe.run()
        case "verify-activity-recording":
            guard Headless.isOn, Profile.verifyDirectory != nil else { throw ControlError("Headless fixture only") }
            let activity = appState.activity
            if command["enable"] as? Bool == true { activity.enable() }
            if command["enable"] as? Bool == false { activity.disableAndDelete() }
            if command["flush"] as? Bool == true { await activity.waitForActivityWrites() }
            return ["enabled": activity.enabled, "busy": activity.updating, "pending": activity.pendingPurge]
        case "voice-press", "voice-release", "voice-transcript", "voice-state", "voice-lock":
            guard Headless.isOn else { throw ControlError("Headless voice only") }
            switch name {
            case "voice-press":
                simulatedCoordinator.fixture = simulatedVoice
                simulatedCoordinator.start()
            case "voice-release": if voiceBar.mic == .listening { simulatedCoordinator.toggle() }
            case "voice-transcript":
                let line = try text("text")
                if command["final"] as? Bool == true { simulatedVoice.report?(.final(line)) }
                else { simulatedVoice.report?(.partial(line)) }
            case "voice-lock": SystemSleepLockObserver.shared.interrupt()
            default: break
            }
            return ["listening": simulatedVoice.isRunning, "visible": voiceBar.panel != nil,
                    "effects": simulatedVoice.effects.count, "pending": voiceBar.session.pendingApproval != nil]
        case "verify-guide-overlay":
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.airshiplabs.wield.fixture",
                  let pid = pid_t(exactly: try number("pid")),
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { throw ControlError("No fixture") }
            let center = try point("x", "y")
            let capture = CGRect(x: center.x - 100, y: center.y - 30, width: 200, height: 60)
            let target = ScreenGeometry.flipped(capture, primaryScreenHeight: Probe.primaryScreenHeight)
            guard voiceBar.start(target: target) else { throw ControlError("No voice bar") }
            voiceBar.route("Show the button")
            let reply = GuideReply(#"Here. <wield_annotations>{"ttl":10,"annotations":[{"kind":"highlight","rect":[0.1,0.2,0.8,0.6]}]}</wield_annotations>"#)
            voiceBar.guide(reply, index: 1, capture: capture) { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
            let visible = voiceBar.marks.windows.contains { $0.isVisible && $0.ignoresMouseEvents && $0.frame.intersects(target) }
            return ["visible": visible, "passive": !NSApp.isActive && voiceBar.panel?.isKeyWindow == false]
        case "verify-guide-stop":
            voiceBar.stop()
        case "verify-grounding":
            guard let pid = pid_t(exactly: try number("pid")) else { throw ControlError("Invalid fixture pid") }
            return try await GroundingProbe.fixture(reader: reader, pid: pid, fieldCenter: point("x", "y"))
        case "state":
            return state
        case "key":
            try await InputSynthesizer.key(
                code: CGKeyCode(try number("code")),
                flags: InputSynthesizer.flags(named: command["modifiers"] as? [String] ?? [])
            )
        case "type":
            try await InputSynthesizer.type(try text("text"))
        case "move":
            try await InputSynthesizer.move(to: try point("x", "y"))
        case "click":
            try await InputSynthesizer.click(at: try point("x", "y"))
        case "drag":
            try await InputSynthesizer.drag(from: try point("x1", "y1"), to: try point("x2", "y2"))
        case "scroll":
            try await InputSynthesizer.scroll(deltaY: Int32(try number("deltaY")))
        case "screenshot":
            let crop = command["width"] == nil ? nil : CGRect(
                origin: try point("x", "y"),
                size: CGSize(width: try number("width"), height: try number("height"))
            )
            let picture = Headless.isOn
                ? try Headless.picture(of: crop)
                : try await ScreenSnapshot.mainDisplayPNG(croppedTo: crop)
            try picture.write(to: URL(fileURLWithPath: try text("path")))
        case "select-connection":
            appState.settings.selectedID = try connection(named: try text("name")).id
        case "write-api-key":
            Keychain.write(try text("key"), account: try connection(named: try text("name")).id.uuidString)
        default:
            throw ControlError("unknown command \"\(name)\"")
        }
        return [:]
    }

    private func connection(named name: String) throws -> ConnectionConfig {
        guard let connection = appState.settings.connections.first(where: { $0.name == name }) else {
            throw ControlError("no connection named \"\(name)\"")
        }
        return connection
    }

    private var state: [String: Any] {
        let pointer = ScreenGeometry.flipped(Desktop.pointer, primaryScreenHeight: Probe.primaryScreenHeight)
        var result: [String: Any] = [
            "pid": Int(ProcessInfo.processInfo.processIdentifier),
            "accessibility": Permissions.accessibilityGranted,
            "screenRecording": Permissions.screenRecordingGranted,
            "pointer": ["x": Double(pointer.x), "y": Double(pointer.y)],
            "active": NSApp.isActive,
            "windowsInView": Headless.windowsInView,
            "version": appState.version,
            "appMenu": NSApp.mainMenu?.items.first?.submenu?.items.map(\.title) ?? [],
            "updatesEnabled": appState.canCheckForUpdates,
            "updaterStarted": updater.isStarted,
            "pointMode": pointMode.probe,
            "panel": chatPanel.probe,
            "connections": appState.settings.connections.map(\.name),
            "globalShortcutCount": HotKeyCenter.shared.globalShortcutCount,
            "pointShortcut": appState.hotKey.display,
            "askShortcut": appState.askHotKey.display,
        ]
        let settings = NSApp.windows.first { $0.title == "Wield Settings" && $0.isVisible }
        result["settingsVisible"] = settings != nil
        result["settingsFrame"] = settings.map { Probe.topLeft(appKitRect: $0.frame) }
        result["frontmostApp"] = NSWorkspace.shared.frontmostApplication?.localizedName
        result["selectedConnection"] = appState.settings.selected.map {
            $0.title(reportedModel: appState.reportedModels[$0.id])
        }
        result["shortcutError"] = appState.hotKeyError ?? appState.askHotKeyError
        return result
    }
}
#endif
