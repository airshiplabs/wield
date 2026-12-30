#if WIELD_TEST_HOOKS
import SwiftUI
import WieldCore

@MainActor enum ActivityUIProbe {
    static func run() async throws -> [String: Bool] {
        guard Headless.isOn, let output = Profile.verifyDirectory else { throw ControlError("No fixture") }
        let suite = "activity." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { throw ControlError("No defaults") }
        let board = NSPasteboard.withUniqueName()
        defer {
            defaults.removePersistentDomain(forName: suite)
            board.releaseGlobally()
        }
        let profile = Profile.directory
        let folder = profile.appendingPathComponent("Activity")
        let log = folder.appendingPathComponent("activity.jsonl")
        let now = Date(timeIntervalSince1970: 1_730_556_000)
        let activity = ActivityController(profile: profile, defaults: defaults, domain: suite, clock: { now })
        let state = AppState(voice: VoicePreferences(defaults: defaults), activity: activity)
        var results = [String: Bool]()
        let fm = FileManager.default
        activity.opened()
        defer { activity.closed() }

        func settle() async throws {
            let deadline = ContinuousClock.now + .seconds(2)
            while activity.busy && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
            guard !activity.busy else { throw ControlError("Operation timed out") }
        }

        func capture(_ name: String, filter: ActivityFilter = ActivityFilter(), expanded: UUID? = nil,
                     sheet: ActivityConfirmation? = nil) async throws {
            let size = switch name {
            case "compact": NSSize(width: 520, height: 400)
            case "settings": NSSize(width: 540, height: 620)
            default: NSSize(width: 720, height: 560)
            }
            state.settingsTab = "Activity"
            let body = Group {
                if name == "settings" {
                    SettingsView(appState: state)
                } else {
                    ActivityView(activity: activity, settings: {}, board: board,
                                 filter: filter, expanded: expanded, selection: expanded)
                }
            }
            .frame(width: size.width, height: size.height)
            .overlay {
                if let sheet {
                    Color.black.opacity(0.18)
                    ActivitySheet(intent: sheet, activity: activity)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .shadow(radius: 12)
                }
            }
            .environment(\.openURL, OpenURLAction { _ in .discarded })
            for mode in ["light", "dark"] {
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

        let controller = ActivityWindowController()
        controller.show(activity: activity, settings: {})
        let window = controller.window
        controller.show(activity: activity, settings: {})
        results["window"] = window != nil && window === controller.window && !NSApp.isActive
            && Headless.windowsInView.isEmpty && window?.isKeyWindow == false
        window?.close()
        try await capture("off")
        activity.changeRetention(.fortnight)
        results["off"] = !activity.enabled && !fm.fileExists(atPath: folder.path)
        activity.enable()
        try await settle()
        try await capture("empty")
        let saved = ActivityController(profile: profile, defaults: defaults, domain: suite)
        results["settings"] = saved.enabled && saved.retention == .fortnight && activity.records.isEmpty
        guard let editor = ActivityTarget(bundleID: "org.example.Editor", name: "Editor"),
              let long = ActivityTarget(bundleID: "org.example.Reader", name: String(repeating: "Reader ", count: 9) + "X")
        else { throw ControlError("Missing targets") }
        results["secret"] = ActivityRecord(.mcpClick, target: editor, verdict: .asked, outcome: .completed,
                                          agentID: String(repeating: "a", count: 64)) == nil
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
        try await settle()
        guard let first = activity.records.first, let last = activity.records.last,
              activity.records.count == actions.count else { throw ControlError("Missing rows") }
        let filtered = ActivityFilter(source: .voice, result: .completed, query: "guide")
        results["filter"] = activity.records.filter(filtered.includes).map(\.actionKind) == [.voiceGuide]
            && activity.affected(by: .week) == 1
        try await capture("timeline")
        try await capture("filtered", filter: filtered)
        try await capture("no-match", filter: .init(query: "Unavailable"))
        try await capture("detail", expanded: first.id)
        try await capture("compact", filter: .init(app: long.appName), expanded: last.id)
        try await capture("settings")
        try await capture("delete", expanded: first.id, sheet: .delete(first))
        try await capture("clear", filter: filtered, sheet: .clear)
        try await capture("disable", sheet: .disable)
        // NSPasteboard.types adds the legacy NSStringPboardType alias. Check each actual item.
        results["copy"] = !first.canReplay && activity.copy(first, to: board)
            && board.pasteboardItems?.map(\.types) == [[.string]]
            && board.string(forType: .string) == first.details
        let audit = profile.appendingPathComponent("MCP/audit.jsonl")
        try fm.createDirectory(at: audit.deletingLastPathComponent(), withIntermediateDirectories: true)
        try MCPAuditLog(path: audit.path).append(agent: "codex", bundle: editor.bundleID, kind: .type,
                                                control: 10, verdict: .denied)
        let auditBytes = try Data(contentsOf: audit)
        ActivityConfirmation.delete(first).apply(to: activity)
        try await settle()
        results["delete"] = !activity.records.contains(first) && !activity.copy(first, to: board)
            && activity.records.count == actions.count - 1
        ActivityConfirmation.shorten(.week).apply(to: activity)
        try await settle()
        results["shorten"] = activity.retention == .week && !activity.records.contains(last)
        let token = activity.token
        ActivityConfirmation.clear.apply(to: activity)
        try await settle()
        activity.record(first, token: token)
        activity.reload()
        try await settle()
        results["clear"] = try activity.enabled && activity.records.isEmpty && !fm.fileExists(atPath: log.path)
            && auditBytes == Data(contentsOf: audit)
        let obstacle = folder.appendingPathComponent("obstacle")
        try Data().write(to: obstacle)
        ActivityConfirmation.disable.apply(to: activity)
        try await settle()
        activity.enable()
        results["blocked"] = activity.pendingPurge && !activity.enabled && activity.records.isEmpty
            && ActivityController(profile: profile, defaults: defaults, domain: suite).pendingPurge
        try await capture("error")
        try fm.removeItem(at: obstacle)
        activity.disableAndDelete()
        try await settle()
        results["retry"] = try !activity.pendingPurge && !activity.enabled && !fm.fileExists(atPath: folder.path)
            && auditBytes == Data(contentsOf: audit)
        return results
    }
}
#endif
