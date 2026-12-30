import Foundation

/// What Wield read at a step's target right before the step.
public struct StepTarget: Sendable, Equatable {
    /// Where the target sits, as far as Wield could read it.
    public enum Place: Sendable, Equatable {
        /// Wield found no element there, or could not read its frame, or could not walk up
        /// from it to its window. Wield cannot tell what the step acts on.
        case unread
        /// Wield walked up from the element to its window and passed no web area.
        case native
        /// The element or one of its parents is a web area (`AXWebArea`): a page in a browser,
        /// a web view, or an Electron window. The page can read a field there on every input
        /// event. `page` is the address of the nearest web area's page, from `page(from:)`, nil
        /// when Wield could not read it. A frame with its own web area is its own page.
        case web(page: String?)
    }

    public let appPID: Int32
    public let appName: String
    public let bundleIdentifier: String?
    var shownAppName: String { TextFlattening.appName(appName) }
    /// The nearest kind Wield knows within 3 parents of the element, nil for none.
    public let kind: PointControl.Kind?
    /// The label the card names: the first of `labels`, as the scan reads it.
    public let label: String?
    /// Every label source Wield read, in order, none of them blank: for a control that takes no
    /// text, its value, title, description, and first child text. The gate judges each one.
    public let labels: [String]
    public let isSecure: Bool
    /// The element or one of its 3 nearest parents is editable and holds a string value or
    /// a selection.
    public let takesText: Bool
    /// The control's frame when `kind` is set, else the hit element's. Nil with no element.
    public let frame: CGRect?
    /// `unread` whenever `frame` is nil.
    public let place: Place

    /// A page's address with no fragment, so a jump to an anchor stays on the same page.
    public static func page(from url: URL) -> String {
        String(url.absoluteString.prefix { $0 != "#" })
    }

    public init(
        appPID: Int32,
        appName: String,
        bundleIdentifier: String? = nil,
        kind: PointControl.Kind?,
        label: String?,
        labels: [String]? = nil,
        isSecure: Bool,
        takesText: Bool,
        frame: CGRect?,
        place: Place
    ) {
        self.appPID = appPID
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.kind = kind
        self.label = label
        self.labels = (labels ?? [label].compactMap { $0 }).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self.isSecure = isSecure
        self.takesText = takesText
        self.frame = frame
        self.place = frame == nil ? .unread : place
    }

    /// A target in an app where Wield found no element it could read.
    public static func unread(appPID: Int32, appName: String) -> StepTarget {
        StepTarget(appPID: appPID, appName: appName, kind: nil, label: nil, isSecure: false, takesText: false, frame: nil, place: .unread)
    }

    /// True when `second`, read after the pointer arrived, is this target. A hover style can
    /// move or resize an element's box, so when `sameElement` says the point still hits the
    /// element read first, the frame may differ. Every other field must be equal.
    public func matchesAfterPointerArrived(_ second: StepTarget, sameElement: Bool) -> Bool {
        if self == second { return true }
        guard sameElement, (frame == nil) == (second.frame == nil) else { return false }
        return appPID == second.appPID && appName == second.appName && bundleIdentifier == second.bundleIdentifier && kind == second.kind && label == second.label
            && labels == second.labels && isSecure == second.isSecure && takesText == second.takesText && place == second.place
    }

    /// True when `focused`, the field that has the keyboard after a typeAt's click, is this
    /// field. Even the same element can change to a password field after a click.
    /// Another text field at the point, such as one a page script focused on the click, is not.
    public func isJudgedField(_ focused: StepTarget?, sameElement: Bool) -> Bool {
        guard !isSecure, let focused else { return false }
        return matchesAfterPointerArrived(focused, sameElement: sameElement)
    }

    /// True when a typeAt at `point`, whose target the gate read as this, may type into
    /// `focused`, the field that has the keyboard after its click. A target that takes text
    /// keeps `isJudgedField`. A target that does not reached the click only through Approve on
    /// the ask that Wield cannot tell the point is a text field, so the click can open a field
    /// there: `focused` must hold the point, be in the same app and place, take text, and not
    /// be a password field. In a web area the place is the page. A place Wield could not read,
    /// and a page that `StepRisk.approvable` cannot name, never match, since Wield cannot tell
    /// that the field is in the same one.
    public func typeAtMayType(into focused: StepTarget?, sameElement: Bool, at point: CGPoint) -> Bool {
        guard !isSecure else { return false }
        if takesText { return isJudgedField(focused, sameElement: sameElement) }
        guard let focused, focused.takesText, !focused.isSecure, focused.frame?.contains(point) == true else { return false }
        if place == .unread { return false }
        if case let .web(page) = place, StepRisk.approvable(page) == nil { return false }
        return focused.appPID == appPID && focused.appName == appName && focused.bundleIdentifier == bundleIdentifier
            && focused.place == place
    }

    /// Why `found`, read at this pressed control's centre, does not show this control, or nil
    /// when it does. A press that falls back to a click posts only where it does. The read must
    /// have found the scanned control itself, `sameControl`, so a control nested at the centre
    /// stops the click whatever it reads as. Every field but the frame must equal this one's.
    /// With the pointer at `pointerAt`, the frame must also keep that centre.
    public func pressMismatch(_ found: StepTarget?, sameControl: Bool, pointerAt centre: CGPoint?) -> String? {
        guard sameControl else { return "control" }
        guard let found, matchesAfterPointerArrived(found, sameElement: true) else { return "fields" }
        guard let centre else { return nil }
        return found.frame.map { CGPoint(x: $0.midX, y: $0.midY) } == centre ? nil : "centre"
    }

    /// The field an approval of text into it names: a web target on a page whose address can
    /// name the page. A `replace`, a `type`, and a `typeAt` into one field give the same field.
    public var webField: WebField? {
        guard !isSecure, case let .web(page) = place, let page = StepRisk.approvable(page), let frame else { return nil }
        return WebField(appPID: appPID, page: page, frame: frame, kind: kind, label: label)
    }
}

/// A web field the user approved text into in a task: its app, page, frame, kind, and label.
public struct WebField: Sendable, Equatable {
    public let appPID: Int32
    public let page: String
    public let frame: CGRect
    public let kind: PointControl.Kind?
    public let label: String?
}
