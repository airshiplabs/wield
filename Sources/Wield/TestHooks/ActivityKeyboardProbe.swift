#if WIELD_TEST_HOOKS
import SwiftUI
import WieldCore

/// Runs only inside the desktop verifier's exclusive session on the Mac runner.
@MainActor enum ActivityKeyboardProbe {
    static func run() async throws -> [String: Bool] {
        guard !Headless.isOn, let directory = Profile.verifyDirectory,
              ProcessInfo.processInfo.environment["WIELD_VERIFY_DIR"] != nil else {
            throw ControlError("Requires a desktop fixture")
        }
        let suite = "activity." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite),
              let row = ActivityRecord(.askWithoutPointing, target: nil, verdict: .notApplicable, outcome: .completed)
        else { throw ControlError("Missing fixture") }
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = directory.appendingPathComponent(suite)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let activity = ActivityController(profile: profile, defaults: defaults, domain: suite)
        activity.opened()
        defer { activity.closed() }
        activity.enable()
        activity.record(row, token: activity.token)
        try await until("loading the entry") { !activity.updating && activity.records.count == 1 }
        let log = profile.appendingPathComponent("Activity/activity.jsonl")
        let before = try Data(contentsOf: log)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 720, height: 560),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        Desktop.activateApp()
        Desktop.show(window)
        Desktop.giveKeys(to: window)
        try await until("focusing the window") { NSApp.isActive && window.isKeyWindow }

        var results = [String: Bool]()
        for (name, code) in [("return", 36), ("escape", 53)] {
            window.contentView = NSHostingView(rootView: ActivitySettingsView(activity: activity, confirmation: .disable))
            try await until("presenting the sheet for \(name)") { window.attachedSheet?.isKeyWindow == true && !activity.updating }
            guard NSApp.isActive, window.attachedSheet === NSApp.keyWindow else { throw ControlError("Sheet lost focus") }
            try await InputSynthesizer.key(code: CGKeyCode(code), flags: [])
            try await until("dismissing the sheet after \(name)") { window.attachedSheet == nil && window.isKeyWindow && !activity.updating }
            results[name] = try activity.enabled && activity.records.map(\.id) == [row.id] && Data(contentsOf: log) == before
        }

        window.contentView = NSHostingView(rootView: ActivityView(activity: activity, settings: {}, board: board,
                                                                 selection: row.id))
        try await until("mounting the timeline") {
            NSApp.isActive && window.isKeyWindow && !activity.updating && !activity.records.isEmpty
        }
        window.contentView?.layoutSubtreeIfNeeded()
        try await InputSynthesizer.key(code: 3, flags: .maskCommand)
        try await until("focusing Search") { window.firstResponder is NSTextView }
        guard let editor = window.firstResponder as? NSTextView, window.isKeyWindow, NSApp.isActive else {
            throw ControlError("Search lost focus")
        }
        editor.insertText("Ask", replacementRange: editor.selectedRange())
        try await InputSynthesizer.key(code: 51, flags: [])
        try await until("editing Search") { editor.string == "As" }
        results["search"] = try window.attachedSheet == nil && activity.records.map(\.id) == [row.id]
            && Data(contentsOf: log) == before
        return results
    }

    private static func until(_ stage: String, _ ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while !ready() {
            guard ContinuousClock.now < deadline else { throw ControlError("Timed out while \(stage)") }
            try await Task.sleep(for: .milliseconds(30))
        }
    }
}
#endif
