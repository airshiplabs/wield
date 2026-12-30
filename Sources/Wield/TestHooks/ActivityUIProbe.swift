#if WIELD_TEST_HOOKS
import SwiftUI
import WieldCore

@MainActor enum ActivityUIProbe {
    private static func listScrollView(_ view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, scroll.documentView is NSTableView { return scroll }
        for subview in view.subviews {
            if let scroll = listScrollView(subview) { return scroll }
        }
        return nil
    }

    private static func inertText(in view: NSView, expected: String, excluded: [String]) -> Bool {
        var nodes = view.accessibilityChildren() ?? []
        var found = false
        var seen = Set<ObjectIdentifier>()
        while let child = nodes.popLast() {
            guard let node = child as? NSObject else { return false }
            guard seen.insert(ObjectIdentifier(node)).inserted else { continue }
            // SwiftUI exposes the standard methods without protocol conformance.
            // AppKit outline rows and cells expose only the attribute API.
            func read(_ method: Selector, _ attribute: NSAccessibility.Attribute) -> AnyObject? {
                if node.responds(to: method) { return node.perform(method)?.takeUnretainedValue() }
                let query = NSSelectorFromString("accessibilityAttributeValue:")
                guard node.responds(to: query) else { return nil }
                return node.perform(query, with: attribute.rawValue)?.takeUnretainedValue()
            }
            let role = read(#selector(NSView.accessibilityRole), .role) as? String
            guard seen.count <= 1000, role != nil, role != NSAccessibility.Role.link.rawValue else { return false }
            let label = read(#selector(NSView.accessibilityLabel), .description) as? String
            let value = read(#selector(NSView.accessibilityValue), .value) as? String
            for text in [label, value].compactMap({ $0 }) {
                if excluded.contains(where: { text.contains($0) }) { return false }
                if text.contains(expected) { found = true }
            }
            nodes.append(contentsOf: read(#selector(NSView.accessibilityChildren), .children) as? [Any] ?? [])
        }
        return found
    }

    @MainActor private final class ProbeSession {
        let activity: ActivityController
        let state: AppState
        let output: URL
        let board = NSPasteboard.withUniqueName()
        let literal = "[Editor](example:)"
        let excluded = ["probe-sec-9941", "top-secret-body", "\u{202E}"]
        var results = [String: Bool]()
        private var actions = CGRect.zero

        init(activity: ActivityController, defaults: UserDefaults, output: URL) {
            self.activity = activity
            self.state = AppState(voice: VoicePreferences(defaults: defaults), activity: activity)
            self.output = output
        }

        func settle() async throws {
            let deadline = ContinuousClock.now + .seconds(2)
            while activity.updating && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
            guard !activity.updating else { throw ControlError("Operation timed out") }
        }

        func capture(_ name: String, filter: ActivityFilter = ActivityFilter(), expanded: UUID? = nil,
                     sheet: ActivityConfirmation? = nil) async throws {
            let size = switch name {
            case "compact": NSSize(width: 520, height: 400)
            case "settings", "disable": NSSize(width: 540, height: 620)
            default: NSSize(width: 720, height: 560)
            }
            state.settingsTab = "Activity"
            let body = Group {
                if name == "settings" || name == "disable" {
                    SettingsView(appState: self.state, agents: nil)
                } else {
                    ActivityView(activity: self.activity, settings: {}, board: self.board,
                                 filter: filter, expanded: expanded, selection: expanded,
                                 simulateReducedMotion: name == "compact", reportActions: { self.actions = $0 })
                }
            }
            .frame(width: size.width, height: size.height)
            .overlay {
                if let sheet {
                    Color.black.opacity(0.18)
                    ActivitySheet(intent: sheet, activity: self.activity)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .shadow(radius: 12)
                }
            }
            .transformEnvironment(\.accessibilityEnabled) { if name == "inert" { $0 = true } }
            .environment(\.openURL, OpenURLAction { _ in .discarded })
            for mode in ["light", "dark"] {
                actions = .zero
                let panel = NSPanel(contentRect: CGRect(origin: .zero, size: size),
                                    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                panel.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                let view = NSHostingView(rootView: body.environment(\.colorScheme, mode == "light" ? .light : .dark))
                panel.contentView = view
                Desktop.show(panel)
                defer { panel.orderOut(nil); panel.contentView = nil }
                try await Task.sleep(for: .milliseconds(200))
                try await settle()
                view.layoutSubtreeIfNeeded()
                if name == "inert" {
                    results["inert-" + mode] = ActivityUIProbe.inertText(in: view, expected: literal, excluded: excluded)
                    continue
                }
                if name == "compact" {
                    guard let scroll = ActivityUIProbe.listScrollView(view), let document = scroll.documentView else {
                        throw ControlError("Missing timeline")
                    }
                    let clip = scroll.contentView
                    let end = max(0, document.bounds.height - clip.bounds.height)
                    clip.scroll(to: CGPoint(x: 0, y: document.isFlipped ? end : 0))
                    scroll.reflectScrolledClipView(clip)
                    try await Task.sleep(for: .milliseconds(120))
                    view.layoutSubtreeIfNeeded()
                    let visible = view.convert(clip.bounds, from: clip)
                    results["compact-" + mode] = !actions.isEmpty && visible.contains(actions)
                }
                guard view.bounds.size == size, !NSApp.isActive, !panel.isKeyWindow, Headless.windowsInView.isEmpty,
                      let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                    throw ControlError("Unexpected view or desktop state")
                }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                guard let data = bitmap.representation(using: .png, properties: [:]),
                      let decoded = NSBitmapImageRep(data: data),
                      decoded.pixelsWide == bitmap.pixelsWide, decoded.pixelsHigh == bitmap.pixelsHigh else {
                    throw ControlError("Invalid image")
                }
                var colors = Set<NSColor>()
                for x in stride(from: 0, to: decoded.pixelsWide, by: 7) {
                    for y in stride(from: 0, to: decoded.pixelsHigh, by: 7) {
                        if let color = decoded.colorAt(x: x, y: y) { colors.insert(color) }
                    }
                }
                guard colors.count > 8 else { throw ControlError("Blank image") }
                try data.write(to: output.appendingPathComponent("activity-\(mode)-\(name).png"))
            }
        }
    }

    static func run() async throws -> [String: Bool] {
        guard Headless.isOn, let output = Profile.verifyDirectory else { throw ControlError("No fixture") }
        let suite = "activity." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { throw ControlError("No defaults") }
        let profile = Profile.directory
        let folder = profile.appendingPathComponent("Activity")
        let log = folder.appendingPathComponent("activity.jsonl")
        let now = Date(timeIntervalSince1970: 1_730_556_000)
        let activity = ActivityController(profile: profile, defaults: defaults, domain: suite, clock: { now })
        let session = ProbeSession(activity: activity, defaults: defaults, output: output)
        let fm = FileManager.default
        activity.opened()
        defer {
            activity.closed()
            session.board.releaseGlobally()
            defaults.removePersistentDomain(forName: suite)
        }

        let controller = ActivityWindowController()
        controller.show(activity: activity, settings: {})
        let window = controller.window
        controller.show(activity: activity, settings: {})
        session.results["window"] = window != nil && window === controller.window && !NSApp.isActive
            && Headless.windowsInView.isEmpty && window?.isKeyWindow == false
        window?.close()
        try await session.capture("off")
        activity.changeRetention(.fortnight)
        session.results["off"] = !activity.enabled && !fm.fileExists(atPath: folder.path)
        activity.enable()
        try await session.settle()
        try await session.capture("empty")
        let saved = ActivityController(profile: profile, defaults: defaults, domain: suite)
        session.results["settings"] = saved.enabled && saved.retention == .fortnight && activity.records.isEmpty
        guard let editor = ActivityTarget(bundleID: "org.example.Editor", name: "Editor"),
              let long = ActivityTarget(bundleID: "org.example.Reader", name: String(repeating: "Reader ", count: 9) + "X")
        else { throw ControlError("Missing targets") }
        session.results["secret"] = ActivityRecord(.mcpClick, target: editor, verdict: .asked, outcome: .completed,
                                          agentID: String(repeating: "a", count: 64)) == nil
        let invalid = session.excluded.prefix(2).compactMap { ActivityTarget(bundleID: editor.bundleID, name: "Notes sk-" + $0) }
        guard invalid.isEmpty, let agent = AgentActivity(activity, bundle: editor.bundleID,
            name: "\u{202E}" + session.literal, agent: "task-runner") else { throw ControlError("Unexpected metadata") }
        let secure = PointControl(id: 1, kind: .textField, label: "Private", isSecure: true)
        let calls = [MCPCall(name: "click", arguments: ["label": "Private"]), MCPCall(name: "click", arguments: ["id": 1])]
        session.results["secure"] = calls.allSatisfy { $0?.safeForHistory(in: [secure]) == false }
        agent.finish(.click, .denied, .denied, control: 251)
        agent.typedBeforeSubmit(.asked, control: 2)
        agent.finish(.press, .asked, .paused, control: 2)
        agent.dispatched(.type, .asked, .paused, control: 2)
        await activity.waitForActivityWrites()
        let rows = activity.records
        guard let pressed = rows.first else { throw ControlError("Missing submitted action") }
        session.results["submit"] = rows.map(\.actionKind) == [.mcpPress, .mcpType, .mcpClick]
            && rows.map(\.outcome) == [.paused, .completed, .denied] && rows.last?.controlID == nil
            && rows.allSatisfy { $0.timestamp == now }
        try await session.capture("inert", expanded: pressed.id)
        let bytes = try String(contentsOf: log, encoding: .utf8)
        session.results["plain"] = activity.copy(pressed, to: session.board) && session.board.string(forType: .string) == pressed.details
            && pressed.details.contains(session.literal) && !session.excluded.contains { bytes.contains($0) || pressed.details.contains($0) }
        let future = now.addingTimeInterval(301)
        guard let stale = ActivityRecord(.askWithoutPointing, target: nil, verdict: .notApplicable,
            outcome: .completed, timestamp: future, now: future) else { throw ControlError("Invalid sample") }
        activity.record(stale, token: activity.token)
        await activity.waitForActivityWrites()
        session.results["skipped"] = activity.records == rows && !activity.loadFailed && activity.notice == nil
        activity.clearAll()
        try await session.settle()
        let actions: [(ActivityActionKind, ActivityTarget, ActivityVerdict, ActivityOutcome, Int)] = [
            (.mcpType, editor, .denied, .denied, 0), (.voiceGuide, editor, .auto, .completed, 60),
            (.pointAsk, editor, .notApplicable, .completed, 86400), (.voiceMenu, editor, .asked, .failed, 172800),
            (.mcpClick, long, .asked, .completed, 691200),
        ]
        for (index, item) in actions.enumerated() {
            let (kind, target, verdict, outcome, age) = item
            let id = UUID(uuidString: "00000000-0000-4000-8000-00000000000\(index)")!
            let row = ActivityRecord(kind, target: target, verdict: verdict, outcome: outcome,
                agentID: kind.surface == .mcp ? (index == 0 ? "codex" : String(repeating: "w", count: 64)) : nil,
                controlID: kind.surface == .mcp ? 10 : nil, id: id, timestamp: now.addingTimeInterval(-Double(age)))
            activity.record(row, token: activity.token)
        }
        activity.reload()
        try await session.settle()
        guard let first = activity.records.first, let last = activity.records.last,
              activity.records.count == actions.count else { throw ControlError("Missing rows") }
        let filtered = ActivityFilter(source: .voice, result: .completed, query: "guide")
        session.results["filter"] = activity.records.filter(filtered.includes).map(\.actionKind) == [.voiceGuide]
            && activity.affected(by: .week) == 1
        try await session.capture("timeline")
        try await session.capture("filtered", filter: filtered)
        try await session.capture("no-match", filter: .init(query: "Unavailable"))
        try await session.capture("detail", expanded: first.id)
        try await session.capture("compact", filter: .init(app: long.appName), expanded: last.id)
        try await session.capture("settings")
        try await session.capture("delete", expanded: first.id, sheet: .delete(first))
        try await session.capture("clear", filter: filtered, sheet: .clear)
        try await session.capture("disable", sheet: .disable)
        // NSPasteboard.types adds the legacy NSStringPboardType alias. Check each actual item.
        session.results["copy"] = !first.canReplay && activity.copy(first, to: session.board)
            && session.board.pasteboardItems?.map(\.types) == [[.string]]
            && session.board.string(forType: .string) == first.details
        let audit = profile.appendingPathComponent("MCP/audit.jsonl")
        try fm.createDirectory(at: audit.deletingLastPathComponent(), withIntermediateDirectories: true)
        try MCPAuditLog(path: audit.path).append(agent: "codex", bundle: editor.bundleID, kind: .type,
                                                control: 10, verdict: .denied)
        let auditBytes = try Data(contentsOf: audit)
        activity.reload()
        ActivityConfirmation.delete(first).apply(to: activity)
        try await session.settle()
        session.results["delete"] = !activity.records.contains(first) && !activity.copy(first, to: session.board)
            && activity.records.count == actions.count - 1
        activity.reload()
        ActivityConfirmation.shorten(.week).apply(to: activity)
        try await session.settle()
        session.results["shorten"] = activity.retention == .week && !activity.records.contains(last)
        let token = activity.token
        activity.reload()
        activity.delete(UUID())
        ActivityConfirmation.clear.apply(to: activity)
        try await session.settle()
        activity.record(first, token: token)
        activity.reload()
        try await session.settle()
        session.results["clear"] = try activity.enabled && activity.records.isEmpty && !fm.fileExists(atPath: log.path)
            && auditBytes == Data(contentsOf: audit)
        let obstacle = folder.appendingPathComponent("obstacle")
        try Data().write(to: obstacle)
        activity.reload()
        activity.clearAll()
        ActivityConfirmation.disable.apply(to: activity)
        try await session.settle()
        activity.enable()
        session.results["blocked"] = activity.pendingPurge && !activity.enabled && activity.records.isEmpty
            && ActivityController(profile: profile, defaults: defaults, domain: suite).pendingPurge
        try await session.capture("error")
        try fm.removeItem(at: obstacle)
        activity.disableAndDelete()
        try await session.settle()
        session.results["retry"] = try !activity.pendingPurge && !activity.enabled && !fm.fileExists(atPath: folder.path)
            && auditBytes == Data(contentsOf: audit)
        return session.results
    }
}
#endif
