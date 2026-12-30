import Foundation

/// Decides from Wield's own reading of a step's target, and the model's mark, whether the step
/// runs, waits for the user, or is refused. Screen text can add an ask through the model and
/// can never remove one.
public enum StepRisk {
    public enum Verdict: Sendable, Equatable {
        case run
        /// `grants` is what Approve on this ask lets later steps in the task do with no ask.
        case ask(reason: String, grants: Grant? = nil)
        case refuse(reason: String, check: String)
    }

    /// Optional scope offered alongside one-step approval.
    public enum Grant: Sendable, Equatable {
        /// Clicks, scrolls, and keys on the page at this address.
        case page(String)
        case app
        /// Text into this web field.
        case field(WebField)

        var sentence: String {
            switch self {
            case .app: "Allow ordinary steps in this app for up to 10 steps or 5 minutes."
            case .page: StepRisk.pageGrant
            case .field: StepRisk.fieldGrant
            }
        }
    }

    /// One of Wield's own reasons to ask, before it is shown.
    struct Ask {
        let reason: String
        var grant: Grant?
    }

    static let unknownEffect = "Wield cannot tell what this does."

    /// The first rule that matches decides. A step that acts runs with no ask only at a target
    /// Wield read and placed: outside any web area, or on a page or in a field the user
    /// approved in this task. A step whose target is in Wield's own process is
    /// refused whatever the model marked and whatever the user approved. In the app this is a
    /// second guard: capture gives Wield's own windows no targets, and a step at a point there
    /// pauses before the gate. `pointedPID` is the app the user pointed at, the only app whose
    /// windows the model's screenshot shows, `approvedWebFields` the web fields the user
    /// approved typing into in this task, and `approvedPages` the web pages whose page ask the
    /// user approved in this task.
    static func verdict(
        for step: ActionStep, target: StepTarget?, ownPID: Int32, markedByModel: Bool, formChangedThisTask: Bool,
        heldShortcuts: Set<KeyChord>, pointedPID: Int32?, approvedWebFields: [WebField],
        approvedPages: Set<String>, origin: TaskOrigin = .pointed
    ) -> Verdict {
        if step.enteredText != nil, target?.isSecure == true {
            return .refuse(reason: "Wield does not type into password fields.", check: "secure-field")
        }
        if let target, SensitiveApps.contains(target) {
            return .refuse(reason: "Wield cannot act in a sensitive app.", check: "sensitive-app")
        }
        if case .look = step, origin == .pointed { return .run }
        if target?.appPID == ownPID { return .refuse(reason: "\(OwnWindows.refusal).", check: "own-window") }
        if case let .key(key, modifiers) = step, heldShortcuts.contains(KeyChord(keyCode: key.keyCode, modifiers: modifiers)) {
            return .refuse(reason: "That key is a Wield shortcut, so Wield did not press it.", check: "wield-hotkey")
        }
        if origin == .voiceWholeScreen {
            let refused = Verdict.refuse(reason: "Get a new view of the window before acting.", check: "voice-target")
            if let target, target.appPID != pointedPID {
                let reason = notShownAsk(for: step, target: target, pointedPID: pointedPID)?.reason ?? notShownReason
                return .refuse(reason: reason + " Start a new voice request.", check: "voice-app-changed")
            }
            guard let target, !target.isSecure, target.appPID > 0,
                  target.place != .unread, let id = target.bundleIdentifier, ActionReply.validID(id),
                  ActionReply.validName(target.appName) else { return refused }
            switch step {
            case .annotate: return .run
            case let .openApp(bundle, name), let .focusApp(bundle, name):
                guard ActionReply.validID(bundle), ActionReply.validName(name),
                      !SensitiveApps.contains(bundleIdentifier: bundle, name: name) else { return refused }
                return .ask(reason: "Changing apps requires a fresh view. " + onlyThisStep)
            case let .menu(path, bundle):
                return menuApproval(path: path, bundle: bundle, target: target)
            case .windowLayout, .scroll, .key: break
            default: return refused
            }
            return .ask(reason: onlyThisStep)
        }
        switch step {
        case .openApp, .focusApp, .windowLayout, .menu, .annotate:
            return .refuse(reason: "This step requires a voice preview.", check: "voice-only")
        default: break
        }
        if case let .typeAt(_, point) = step, let refusal = typeAtRefusal(at: point, target: target) { return refusal }
        let place = placeAsk(for: step, target: target, approvedWebFields: approvedWebFields, approvedPages: approvedPages)
        if let place, target == nil || target?.place == .unread { return .ask(reason: place.reason) }
        // A more restrictive step ask must not offer the page or field grant.
        let asks = [
            otherAppTextAsk(for: step, target: target, pointedPID: pointedPID),
            notShownAsk(for: step, target: target, pointedPID: pointedPID),
            stepAsk(for: step, target: target, formChangedThisTask: formChangedThisTask),
            place,
        ].compactMap { $0 }
        // Only the last rule's asks grant, so an ask that grants is Wield's one reason, and
        // Approve never covers a reason the card did not show. A model mark always asks and
        // grants nothing, and Wield's own reason, when it has one, says what the step does.
        guard let first = asks.first else { return markedByModel ? .ask(reason: markedReason) : .run }
        return shown(first, granting: !markedByModel)
    }

    static let markedReason = "The model says this step sends, deletes, buys, or submits."

    /// The ask as the card shows it: with the sentence that says what Approve covers.
    private static func shown(_ ask: Ask, granting: Bool) -> Verdict {
        guard let grant = ask.grant else { return .ask(reason: ask.reason) }
        guard granting else { return .ask(reason: "\(ask.reason) \(onlyThisStep)") }
        return .ask(reason: "\(ask.reason) \(grant.sentence)", grants: grant)
    }

    static let onlyThisStep = "Approve covers only this step."

    /// Rule 6 and the asks that depend on the step's kind. Nil when the step itself gives
    /// Wield no reason to ask.
    private static func stepAsk(for step: ActionStep, target: StepTarget?, formChangedThisTask: Bool) -> Ask? {
        switch step {
        case let .key(key, modifiers) where keyAsks(key, modifiers: modifiers):
            return Ask(reason: "\(ActionKey.name(key, modifiers: modifiers)) can send, submit, or delete.")
        case let .type(text, _) where text.contains(where: \.isNewline),
             let .typeAt(text, _) where text.contains(where: \.isNewline):
            return Ask(reason: lineBreakReason)
        case let .type(text, _) where holdsKeyCharacter(text),
             let .typeAt(text, _) where holdsKeyCharacter(text):
            return Ask(reason: keyCharacterReason)
        case let .typeAt(_, point):
            guard let target, target.takesText, target.place != .unread else {
                return Ask(reason: "Wield cannot tell that \(spot(point))\(target.map { " in \($0.shownAppName)" } ?? "") is a text field.")
            }
            return nil
        case .replace(text: ""):
            return Ask(reason: "It deletes the text.")
        case .click, .press:
            return pointerAsk(for: step, target: target, formChangedThisTask: formChangedThisTask)
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .key, .replace, .type, .scroll, .look:
            return nil
        }
    }

    /// The positive rule's ask when Wield could not read what the step acts on.
    static func unreadReason(for step: ActionStep, target: StepTarget?) -> String {
        let app = target.map { " in \($0.shownAppName)" } ?? ""
        switch step {
        case let .click(point), let .typeAt(_, point), let .scroll(point, _):
            return "Wield cannot tell what is at \(spot(point))\(app)."
        case .press:
            return "Wield cannot tell what is at this spot\(app)."
        case .key, .type(_, nil):
            return "Wield cannot tell what has the keyboard\(app)."
        case .type(_, _?):
            return "Wield cannot read that control\(app)."
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .replace, .look:
            return "Wield cannot read the field\(app)."
        }
    }

    /// Rule 5a: text Wield enters can leave the Mac with no button click. An app the user did
    /// not point at can send it, so a step that enters text there asks every time.
    private static func otherAppTextAsk(for step: ActionStep, target: StepTarget?, pointedPID: Int32?) -> Ask? {
        guard let text = step.enteredText, let target, target.appPID != pointedPID else { return nil }
        return Ask(reason: "\(target.shownAppName) is not the app you pointed at, and it can read \"\(shown(text))\" as soon as Wield enters it.")
    }

    /// Rule 5b: the model's screenshot shows only the windows of the app the user pointed at.
    /// A click, scroll, or key in another app acts where the model saw nothing, and a page
    /// there can read each one with no list word on screen. So any step in another app asks,
    /// every time. A step that enters text there already asked under rule 5a. A step with no
    /// target is left to the rules below.
    private static func notShownAsk(for step: ActionStep, target: StepTarget?, pointedPID: Int32?) -> Ask? {
        guard let target, target.appPID != pointedPID else { return nil }
        switch step {
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .look:
            return nil
        case .key:
            return Ask(reason: "\(target.shownAppName) has the keyboard, and it is not the app you pointed at. \(notShownReason)")
        case .click, .typeAt, .scroll, .press, .replace, .type:
            return Ask(reason: "\(target.shownAppName) is not the app you pointed at. \(notShownReason)")
        }
    }

    static let notShownReason = "That window is not in the screenshot the model saw."

    /// Rule 6: a key that can send, submit, or delete, or any chord with command, option, or control.
    private static func keyAsks(_ key: ActionKey, modifiers: Set<ActionKey.Modifier>) -> Bool {
        [.return, .delete, .forwardDelete, .space].contains(key) || !modifiers.isSubset(of: [.shift])
    }

    static let lineBreakReason = "The text ends a line, which can send or submit."
    static let keyCharacterReason = "The text holds a control character, which can act as a key such as Return or Delete."

    /// AppKit's private-use range for function keys, such as U+F728 forward delete.
    private static let functionKeyCharacters: ClosedRange<UInt32> = 0xF700...0xF8FF

    /// A typed character reaches the app as a key event, and AppKit's key bindings turn control
    /// characters such as U+0003 into Return and U+0008 into Delete, and function-key characters
    /// into their keys.
    private static func holdsKeyCharacter(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            scalar.properties.generalCategory == .control || functionKeyCharacters.contains(scalar.value)
        }
    }

    /// Rules 3 and 4: a typeAt that cannot reach a text field is refused before its click.
    private static func typeAtRefusal(at point: CGPoint, target: StepTarget?) -> Verdict? {
        guard let target else {
            return .refuse(reason: "Wield found no window at \(spot(point)), so Wield did not type there.", check: "no-window")
        }
        if let kind = target.kind, !kind.takesText {
            let label = TextFlattening.snippet(target.label ?? "", limit: PointControl.labelLimit)
            return .refuse(
                reason: "\(spot(point)) in \(target.shownAppName) is the \(kind.noun) \"\(label)\", not a text field, so Wield did not type there.",
                check: "not-a-field"
            )
        }
        return nil
    }

    /// A point as the card and the asks name it, in whole screen points.
    public static func spot(_ point: CGPoint) -> String {
        "\(Int(point.x.rounded())), \(Int(point.y.rounded()))"
    }

    /// Judges every label source Wield read, and names in the ask the source that decided it.
    private static func pointerAsk(for step: ActionStep, target: StepTarget?, formChangedThisTask: Bool) -> Ask? {
        guard let target, target.place != .unread else { return Ask(reason: unreadReason(for: step, target: target)) }
        if target.kind?.takesText == true || (target.kind == nil && target.takesText) { return nil }
        guard let kind = target.kind, let first = target.labels.first else { return Ask(reason: unknownEffect) }
        func shown(_ label: String) -> String { TextFlattening.snippet(label, limit: PointControl.labelLimit) }
        for label in target.labels {
            if let outcome = outcome(of: label) { return Ask(reason: "The \(kind.noun) \"\(shown(label))\" can \(outcome).") }
        }
        // The list holds English words only, so it cannot judge a label in another language,
        // or a label that spells a listed word with a letter from another alphabet.
        if let foreign = target.labels.first(where: { $0.contains { $0.isLetter && !$0.isASCII } }) {
            return Ask(reason: "The label of the \(kind.noun) \"\(shown(foreign))\" has letters outside English, so Wield cannot tell what it does.")
        }
        // A label of symbols only, such as an arrow or a bin, holds no word the list can judge.
        if !target.labels.contains(where: { $0.contains { $0.isLetter || $0.isNumber } }) {
            return Ask(reason: "The label of the \(kind.noun) \"\(shown(first))\" has no letter or digit, so Wield cannot tell what it does.")
        }
        if (kind == .button || kind == .link) && formChangedThisTask {
            return Ask(reason: "An earlier step in this task can change a form, so clicking this \(kind.noun) can submit it.")
        }
        return nil
    }
}
