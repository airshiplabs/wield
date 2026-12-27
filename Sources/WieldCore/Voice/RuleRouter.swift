import Foundation

public struct MenuCommand: Equatable, Sendable {
    public let title: String
    public let shortcut: String?
    /// An additional reason to ask. The executor must still recheck the target and step risk.
    public let requiresHardwareApproval: Bool

    public init(title: String, shortcut: String? = nil) {
        self.title = title
        self.shortcut = shortcut
        requiresHardwareApproval = Self.requiresApproval(title)
    }

    // Keep this additional check conservative. Joining split words can ask on an ordinary
    // title, but punctuation between parts of a destructive verb must not remove an ask.
    private static let risks = (StepRisk.words + ["quit", "authorize", "deauthorize"])
        .map { $0.replacingOccurrences(of: " ", with: "") }

    private static func requiresApproval(_ title: String) -> Bool {
        // Treat unfamiliar scripts, formatting controls and symbol-only labels as unknown.
        guard title.contains(where: \.isLetter),
              title.unicodeScalars.allSatisfy({ $0.isASCII || $0 == "…" }) else { return true }
        let words = title.lowercased().split { !$0.isLetter && !$0.isNumber }
        for index in words.indices {
            let suffix = words[index...].prefix(3).joined()
            if risks.contains(where: suffix.hasPrefix) { return true }
            if suffix.hasPrefix("re") || suffix.hasPrefix("un") {
                if risks.contains(where: suffix.dropFirst(2).hasPrefix) { return true }
            }
        }
        return false
    }
}

/// A snapshot of candidate names. Intents identify requests only. They grant no permission.
public struct RuleRouter: Sendable {
    public struct App: Sendable, Equatable {
        public let name: String
        public let bundleID: String
        public let isRunning: Bool

        public init(name: String, bundleID: String, isRunning: Bool) {
            self.name = name
            self.bundleID = bundleID
            self.isRunning = isRunning
        }
    }

    public enum Control: String, Sendable { case stop, cancel, pause, resume, undo }
    public enum Layout: String, Sendable, CaseIterable { case leftHalf, rightHalf, topHalf, bottomHalf, fill, center, maximize, restore }
    public enum Intent: Sendable, Equatable {
        case control(Control)
        case layout(Layout)
        case openApp(App)
        case focusApp(App)
        case menu(MenuCommand)
    }

    private let apps: [String: [App]]
    private let uiTitles: Set<String>
    private let menus: [(title: String, shortcut: String?, item: MenuCommand)]

    public init(apps: [App] = [], uiTitles: [String] = [], menus: [MenuCommand] = []) {
        self.apps = Dictionary(grouping: apps) { Self.normalize($0.name) }
        self.uiTitles = Set(uiTitles.map { Self.titleKey(Self.normalize($0)) })
        self.menus = menus.map { (Self.normalize($0.title), $0.shortcut.map(Self.normalize), $0) }
    }

    private static func normalize(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
    }

    private static func titleKey(_ normalized: String) -> String {
        normalized.replacingOccurrences(of: " & ", with: " and ")
    }

    static func control(_ text: String) -> Control? {
        let word = normalize(text).trimmingCharacters(in: CharacterSet(charactersIn: " .!?,…"))
        return word == "abort" ? .cancel : Control(rawValue: word)
    }

    public func route(_ utterance: String) -> Intent? {
        if let control = Self.control(utterance) { return .control(control) }
        let text = Self.normalize(utterance)
        guard !text.isEmpty, !uiTitles.contains(Self.titleKey(text)) else { return nil }
        switch text {
        case "left half", "move window to left half": return .layout(.leftHalf)
        case "right half", "move window to right half": return .layout(.rightHalf)
        case "top half", "move window to top half": return .layout(.topHalf)
        case "bottom half", "move window to bottom half": return .layout(.bottomHalf)
        case "fill window": return .layout(.fill)
        case "center window": return .layout(.center)
        case "maximize window": return .layout(.maximize)
        case "restore window": return .layout(.restore)
        default: break
        }
        if text.hasPrefix("menu ") {
            return menu(String(text.dropFirst("menu ".count))).map(Intent.menu)
        }
        return appIntent(text)
    }

    private static let nouns: Set<Substring> = [
        "tab", "section", "button", "dialog", "sidebar", "field", "setting", "menu", "link", "pane", "window",
    ]

    private func appIntent(_ text: String) -> Intent? {
        // Never split a title at "and", infer a bundle from part of a name, or interpret close as quit.
        guard let verb = ["open ", "launch ", "switch to ", "focus "].first(where: text.hasPrefix) else { return nil }
        let name = String(text.dropFirst(verb.count))
        guard let matches = apps[name], matches.count == 1, let app = matches.first,
              !app.bundleID.isEmpty, app.bundleID.allSatisfy({
                  $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-")
              }),
              !uiTitles.contains(Self.titleKey(name)) else { return nil }
        let words = name.precomposedStringWithCompatibilityMapping.split { !$0.isLetter && !$0.isNumber }
        guard !words.contains(where: { Self.nouns.contains($0) || ($0.hasSuffix("s") && Self.nouns.contains($0.dropLast())) })
        else { return nil }
        let target = StepTarget(appPID: 0, appName: app.name, bundleIdentifier: app.bundleID, kind: nil,
                                label: nil, isSecure: false, takesText: false, frame: nil, place: .unread)
        guard !SensitiveApps.contains(target) else { return nil }
        if app.isRunning { return .focusApp(app) }
        return verb == "open " || verb == "launch " ? .openApp(app) : nil
    }

    /// A full title or shortcut takes precedence over a longer title sharing its prefix.
    private func menu(_ query: String) -> MenuCommand? {
        let allowPrefix = query.count >= 3
        var exact: MenuCommand?
        var prefix: MenuCommand?
        var ambiguous = false
        for candidate in menus where !candidate.title.isEmpty {
            if candidate.title == query || candidate.shortcut == query {
                guard exact == nil else { return nil }
                exact = candidate.item
            } else if allowPrefix && candidate.title.hasPrefix(query) {
                if prefix != nil { ambiguous = true }
                prefix = candidate.item
            }
        }
        return exact ?? (ambiguous ? nil : prefix)
    }
}
