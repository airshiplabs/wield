import AppKit
import CoreGraphics
import Carbon
import WieldCore

/// Posts real pointer and key events for a step. Every event carries `marker`, so the input
/// watcher can tell Wield's own input from the user's.
@MainActor
enum InputPoster {
    struct Failure: Error {
        let reason: String
        let check: String
    }

    /// Set in `.eventSourceUserData` on every event Wield posts.
    nonisolated static let marker: Int64 = 0x5749_454C_44

    private static let gap: Duration = .milliseconds(12)

    /// Moves the pointer onto the point, from one point above and left of it, as a hand
    /// arrives. A click or a scroll posts this first, so Wield can read the point again with
    /// the pointer there. A cancel stops it before the next move.
    static func move(to point: CGPoint) async throws(Failure) -> Stop? {
        guard Desktop.allowsLiveInput, !Task.isCancelled else { return .cancelled }
        for event in try [mouse(.mouseMoved, at: CGPoint(x: point.x - 1, y: point.y - 1)), mouse(.mouseMoved, at: point)] {
            if Task.isCancelled { return .cancelled }
            Desktop.post(event)
            try? await Task.sleep(for: gap)
        }
        return nil
    }

    /// Clicks at the point, where `move(to:)` put the pointer. A cancel before the mouse down
    /// posts nothing. Once the mouse down posts, the mouse up posts too, so a cancel never
    /// leaves the button held.
    static func click(at point: CGPoint) async throws(Failure) -> Stop? {
        guard Desktop.allowsLiveInput, !Task.isCancelled else { return .cancelled }
        let down = try mouse(.leftMouseDown, at: point)
        let up = try mouse(.leftMouseUp, at: point)
        if Task.isCancelled { return .cancelled }
        Desktop.post(down)
        try? await Task.sleep(for: gap)
        Desktop.post(up)
        try? await Task.sleep(for: gap)
        return nil
    }

    /// Why Wield stopped posting before the last event.
    enum Stop: Sendable {
        case cancelled
        /// A Wield window holds the keyboard, so the next key would land in it.
        case wieldHasKeys
    }

    /// Who gets the next key event: Wield, `app`, or another app.
    private enum KeyRecipient {
        case wield
        case app
        case other
    }

    /// Reads, on the main actor, which app gets key events: Wield while one of its windows is
    /// key, else the frontmost app.
    private static func keyRecipient(_ app: pid_t) -> KeyRecipient {
        if NSApp.windows.contains(where: \.isKeyWindow) { return .wield }
        return NSWorkspace.shared.frontmostApplication?.processIdentifier == app ? .app : .other
    }

    /// `outcome` says what Wield did, such as "Wield typed nothing".
    private static func keyAppChanged(_ outcome: String) -> Failure {
        Failure(reason: "Another app came to the front, so \(outcome). Point at the app again.", check: "key-app-changed")
    }

    /// Types the text into `app` one character per key event pair, as a keyboard would, with
    /// key code 0 and the character as the event's string. Before each character it reads who
    /// gets key events, then checks for a cancel with no wait between that check and the key
    /// events. It stops at a Wield key window or a cancel, and fails when another app gets keys
    /// with no cancel.
    static func type(_ text: String, into app: pid_t, stillFocused: () async -> Bool) async throws(Failure) -> (typed: Int, stop: Stop?) {
        guard Desktop.allowsLiveInput else { return (0, .cancelled) }
        var typed = 0
        // Focus can change while the AX queue answers. Check the recipient
        // on both sides of that wait, with user cancellation taking priority.
        func interruption() throws(Failure) -> Stop? {
            if Task.isCancelled { return .cancelled }
            switch keyRecipient(app) {
            case .wield: return .wieldHasKeys
            case .other where typed == 0: throw keyAppChanged("Wield typed nothing")
            case .other: throw keyAppChanged("Wield did not type the rest after \(typed) of \(text.count) characters")
            case .app: break
            }
            if IsSecureEventInputEnabled() {
                throw Failure(reason: "Secure keyboard entry is on, so Wield stopped typing.", check: "secure-input")
            }
            return nil
        }
        for character in text {
            if let stop = try interruption() { return (typed, stop) }
            let focused = await stillFocused()
            if let stop = try interruption() { return (typed, stop) }
            guard focused else {
                throw Failure(reason: "Wield could not confirm the focused field, so it stopped typing.", check: "focus-changed")
            }
            let units = Array(String(character).utf16)
            let down = try keyEvent(0, down: true, flags: [])
            let up = try keyEvent(0, down: false, flags: [])
            for event in [down, up] { event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units) }
            if Task.isCancelled { return (typed, .cancelled) }
            Desktop.post(down)
            Desktop.post(up)
            typed += 1
            try? await Task.sleep(for: gap)
        }
        return (typed, nil)
    }

    /// Presses one key into `app` with its modifiers held. It reads who gets key events once
    /// before key down, and posts nothing when a Wield window holds the keyboard or another app
    /// gets keys. It checks for a cancel with no wait before key down. Once key
    /// down posts, key up posts too.
    static func press(_ key: ActionKey, modifiers: Set<ActionKey.Modifier>, into app: pid_t) async throws(Failure) -> Stop? {
        guard Desktop.allowsLiveInput, !Task.isCancelled else { return .cancelled }
        guard !IsSecureEventInputEnabled() else { return .cancelled }
        switch keyRecipient(app) {
        case .wield: return .wieldHasKeys
        case .other: throw keyAppChanged("Wield did not press the key")
        case .app: break
        }
        let flags = modifiers.reduce(into: CGEventFlags()) { flags, modifier in
            switch modifier {
            case .shift: flags.insert(.maskShift)
            case .command: flags.insert(.maskCommand)
            case .option: flags.insert(.maskAlternate)
            case .control: flags.insert(.maskControl)
            }
        }
        let down = try keyEvent(key.keyCode, down: true, flags: flags)
        let up = try keyEvent(key.keyCode, down: false, flags: flags)
        if Task.isCancelled { return .cancelled }
        Desktop.post(down)
        try? await Task.sleep(for: gap)
        Desktop.post(up)
        try? await Task.sleep(for: gap)
        return nil
    }

    /// Scrolls at the point, where `move(to:)` put the pointer, by whole lines. Positive lines
    /// scroll down. A cancel before the wheel event posts nothing.
    static func scroll(at point: CGPoint, lines: Int) async throws(Failure) -> Stop? {
        guard Desktop.allowsLiveInput, !Task.isCancelled else { return .cancelled }
        guard let count = Int32(exactly: lines), count != .min else { return .cancelled }
        // A positive wheel value scrolls up.
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: -count, wheel2: 0, wheel3: 0
        ) else {
            throw Failure(reason: "macOS did not create the input event.", check: "no-event")
        }
        event.location = point
        // A modifier the user holds must not make the scroll a zoom or a sideways scroll.
        event.flags = []
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        if Task.isCancelled { return .cancelled }
        Desktop.post(event)
        try? await Task.sleep(for: gap)
        return nil
    }

    /// A key event with Wield's marker. `type` and `press` build key down and key up before
    /// key down posts, so a failed build never leaves a key held.
    private static func keyEvent(_ code: CGKeyCode, down: Bool, flags: CGEventFlags) throws(Failure) -> CGEvent {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else {
            throw Failure(reason: "macOS did not create the input event.", check: "no-event")
        }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        return event
    }

    private static func mouse(_ type: CGEventType, at point: CGPoint) throws(Failure) -> CGEvent {
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left) else {
            throw Failure(reason: "macOS did not create the input event.", check: "no-event")
        }
        event.flags = []
        if type == .leftMouseDown || type == .leftMouseUp {
            event.setIntegerValueField(.mouseEventClickState, value: 1)
        }
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        return event
    }
}
