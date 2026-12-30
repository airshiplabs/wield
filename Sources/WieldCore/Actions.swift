import Foundation

public struct PointControl: Sendable, Equatable {
    public enum Kind: String, Sendable, Equatable {
        case button
        case link
        case checkBox
        case radioButton
        case popUpButton
        case menuButton
        case textField
        case textArea
        case comboBox

        /// The word the card uses for this kind. No two kinds share one.
        public var noun: String {
            switch self {
            case .button: "button"
            case .link: "link"
            case .checkBox: "checkbox"
            case .radioButton: "radio button"
            case .popUpButton: "pop-up button"
            case .menuButton: "menu button"
            case .textField: "text field"
            case .textArea: "text area"
            case .comboBox: "combo box"
            }
        }

        /// The group of the kind for `ActionScope.canTarget`.
        public var takesText: Bool {
            switch self {
            case .textField, .textArea, .comboBox: true
            case .button, .link, .checkBox, .radioButton, .popUpButton, .menuButton: false
            }
        }
    }

    /// The longest label the card shows. A longer scanned label keeps its first 47 characters.
    public static let labelLimit = 48

    public var id: Int
    public var kind: Kind
    public let label: String?
    public let isSecure: Bool

    public init(id: Int, kind: Kind, label: String?, isSecure: Bool = false) {
        self.id = id
        self.kind = kind
        self.isSecure = isSecure
        self.label = isSecure ? nil : label
    }
}

public enum EditableText: Sendable, Equatable {
    case readOnly
    case replaceable
    case tooLong
}

public enum ActionScope: Sendable, Equatable {
    case unavailable(reason: String)
    case element(text: EditableText, controls: [PointControl], listCut: Bool)

    public static let nothingToActOn = ActionScope.unavailable(reason: "Wield found nothing here that it can act on")
    /// The user pointed at a Wield window, such as Settings. It gets no edit target and no controls.
    public static let ownWindow = ActionScope.unavailable(reason: OwnWindows.refusal)

    /// True when a step may use the control: the scan did not cut the list, the control has a
    /// label, and no other control in its group has the same label. Each kind has its own noun
    /// and one group, so a true result means no other control gets the same card line.
    public func canTarget(control id: Int) -> Bool {
        guard
            case let .element(_, controls, listCut) = self, !listCut,
            controls.count(where: { $0.id == id }) == 1,
            let control = controls.first(where: { $0.id == id }),
            !control.isSecure, let label = control.label
        else { return false }
        return !controls.contains { other in
            other.id != id && other.label == label && other.kind.takesText == control.kind.takesText
        }
    }
}

public typealias WindowLayoutIntent = RuleRouter.Layout
public enum TaskOrigin: Sendable { case pointed, voiceWholeScreen }

public enum ActionStep: Sendable, Equatable {
    case openApp(bundleID: String, name: String)
    case focusApp(bundleID: String, name: String)
    case menu(path: [String], appBundleID: String)
    case windowLayout(WindowLayoutIntent)
    case annotate(AnnotationPlan)
    case replace(text: String)
    case press(control: Int)
    case type(text: String, control: Int?)
    /// A real click at a global top-left screen point.
    case click(at: CGPoint)
    /// Posts nothing. The loop takes a new screenshot after the batch.
    case look
    /// A real click at a global top-left screen point, then the text as key events once the
    /// field there has the keyboard.
    case typeAt(text: String, at: CGPoint)
    /// One key press, with modifiers held, into the app that has the keyboard.
    case key(ActionKey, modifiers: Set<ActionKey.Modifier>)
    /// A line-unit scroll at a global top-left screen point. Positive lines scroll down.
    case scroll(at: CGPoint, lines: Int)
}

/// The keys a step may press. Escape is left out: the run's Esc hotkey would stop the run.
public enum ActionKey: String, Sendable, CaseIterable {
    case `return`, tab, delete, forwardDelete, space, up, down, left, right, pageUp, pageDown, home, end

    public enum Modifier: String, Sendable, CaseIterable { case shift, command, option, control }

    /// The macOS virtual key code, the `kVK_` constant of Carbon's Events.h.
    public var keyCode: UInt16 {
        switch self {
        case .return: 36
        case .tab: 48
        case .delete: 51
        case .forwardDelete: 117
        case .space: 49
        case .up: 126
        case .down: 125
        case .left: 123
        case .right: 124
        case .pageUp: 116
        case .pageDown: 121
        case .home: 115
        case .end: 119
        }
    }

    /// The key as a card line and an ask name it, such as "Command-Return".
    public static func name(_ key: ActionKey, modifiers: Set<Modifier>) -> String {
        let held = [Modifier.control, .option, .shift, .command].filter(modifiers.contains).map { $0.rawValue.capitalized }
        return (held + [key.displayName]).joined(separator: "-")
    }

    private var displayName: String {
        switch self {
        case .return: "Return"
        case .tab: "Tab"
        case .delete: "Delete"
        case .forwardDelete: "Forward Delete"
        case .space: "Space"
        case .up: "Up Arrow"
        case .down: "Down Arrow"
        case .left: "Left Arrow"
        case .right: "Right Arrow"
        case .pageUp: "Page Up"
        case .pageDown: "Page Down"
        case .home: "Home"
        case .end: "End"
        }
    }
}

public struct KeyChord: Sendable, Hashable {
    public let keyCode: UInt16
    public let modifiers: Set<ActionKey.Modifier>

    public init(keyCode: UInt16, modifiers: Set<ActionKey.Modifier>) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public struct ActionPlan: Sendable, Equatable {
    public let steps: [ActionStep]
    /// The indexes of the steps the model marked `"consequential": true`.
    public let markedByModel: Set<Int>
    /// True for a reply with no list or an empty list: the model says the task is done.
    public let finishesTask: Bool

    public init(steps: [ActionStep], markedByModel: Set<Int>, finishesTask: Bool) {
        self.steps = steps
        self.markedByModel = markedByModel
        self.finishesTask = finishesTask
    }
}

public extension ActionStep {
    /// The text a `replace`, `type`, or `typeAt` puts into a field. Nil for any other step.
    var enteredText: String? {
        switch self {
        case let .replace(text), let .type(text, _), let .typeAt(text, _): text
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .press, .click, .look, .key, .scroll: nil
        }
    }

    /// The card line for this step. `replacing` is the text that a `replace` writes over.
    /// `target` is what Wield read at a coordinate step's point, once it has read it.
    func wording(controls: [PointControl], appName: String, replacing: String?, target: StepTarget? = nil) -> String {
        switch self {
        case let .openApp(id, name): return "Open \(name) (\(id))."
        case let .focusApp(id, name): return "Switch to \(name) (\(id))."
        case let .menu(path, _): return "Choose " + path.joined(separator: " › ") + "."
        case let .windowLayout(layout): return "Window layout: " + layout.rawValue + "."
        case .annotate: return "Show marks."
        case let .replace(text):
            let start = TextFlattening.snippet(replacing ?? "", limit: PointControl.labelLimit)
            return text.isEmpty ? "Delete \"\(start)\" in \(TextFlattening.appName(appName))." : "Replace \"\(start)\" in \(TextFlattening.appName(appName)) with:"
        case let .press(id):
            return "Click \(Self.name(of: id, in: controls))."
        case let .type(_, id?):
            return "Add this text at the cursor in \(Self.name(of: id, in: controls)):"
        case .type(_, nil):
            return "Add this text at the cursor in the field with focus in \(TextFlattening.appName(appName)):"
        case let .click(point):
            return "Click \(Self.place(point, target: target))."
        case .look:
            return "Look at the screen."
        case let .typeAt(_, point):
            let place = Self.place(point, target: target)
            return target?.kind != nil && target?.label != nil ? "Type this text into \(place):" : "Type this text \(place):"
        case let .key(key, modifiers):
            let keyName = ActionKey.name(key, modifiers: modifiers)
            return target.map { "Press \(keyName) in \($0.shownAppName)." } ?? "Press \(keyName)."
        case let .scroll(point, lines):
            let count = abs(lines) == 1 ? "1 line" : "\(abs(lines)) lines"
            return "Scroll \(lines < 0 ? "up" : "down") \(count) \(Self.place(point, target: target))."
        }
    }

    private static func place(_ point: CGPoint, target: StepTarget?) -> String {
        guard let target else { return "at \(StepRisk.spot(point))" }
        guard let kind = target.kind, let label = target.label else { return "at \(StepRisk.spot(point)) in \(target.shownAppName)" }
        return "the \(kind.noun) \"\(TextFlattening.snippet(label, limit: PointControl.labelLimit))\" in \(target.shownAppName)"
    }

    private static func name(of id: Int, in controls: [PointControl]) -> String {
        guard let control = controls.first(where: { $0.id == id }) else { return "control \(id)" }
        return "the \(control.kind.noun) \"\(control.label ?? "")\""
    }
}

extension ActionStep {
    var writesText: Bool {
        switch self {
        case .replace, .type: true
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .press, .click, .typeAt, .key, .scroll, .look: false
        }
    }
}
