import AppKit
import ApplicationServices
import WieldCore

// MARK: - Act discovery. All AX handles stay on the reader queue.

struct ActCapture: Sendable {
    let context: PointContext
    let pid: pid_t
    let app: NSRunningApplication
    let edit: EditTarget?
    let controls: [Int: ActTarget]
    let isMCP: Bool

    func registered(_ id: Int) -> Bool {
        if isMCP { return controls[id]?.description.label != nil }
        return context.actions.canTarget(control: id)
    }
}

struct ActTarget: Sendable {
    let description: StepTarget
    let element: AXElementBox
}

struct EditTarget: Sendable {
    let element: AXElementBox
    let range: NSRange
    let original: String
    let snapshot: FieldSnapshot
}

extension ElementReader {
    static let editAncestorLimit = 3
    private static let controlLimit = 100
    private static let scanNodeLimit = 1500
    private static let scanTimeBudget: Duration = .milliseconds(300)
    private static let linkRole = "AXLink"

    func captureForActions(_ target: HoverTarget) async -> ActCapture? {
        await onQueue { self.actionCapture(target) }
    }

    func actionCapture(_ target: HoverTarget) -> ActCapture? {
        dispatchPrecondition(condition: .onQueue(queue))
        let root = target.element.element
        guard let app = allowedApp(for: root, pid: target.pid),
              let name = app.localizedName, canReadText(root) else { return nil }
        let window = element(root, kAXWindowAttribute)
        var context = PointContext(
            appName: name, windowTitle: window.flatMap { string($0, kAXTitleAttribute) },
            documentURL: window.flatMap { string($0, kAXDocumentAttribute) }, role: target.role
        )
        var edit: EditTarget?
        let editable: EditableText
        switch findEdit(for: target) {
        case let .range(found) where !target.isSelection
            || TextFlattening.flatten([found.original], limit: Self.textLimit) == target.paragraph:
            edit = found
            context.text = found.original
            editable = .replaceable
        case .tooLong:
            editable = .tooLong
        case .notEditable, .range:
            context.text = readableText(of: root, paragraph: target.paragraph)
            editable = .readOnly
        }
        let scan = scanControls(from: root, app: app)
        guard canReadText(root), edit.map({ canReadText($0.element.element) }) ?? true else { return nil }
        context.actions = .element(text: editable, controls: scan.controls, listCut: scan.cut)
        return ActCapture(context: context, pid: target.pid, app: app, edit: edit, controls: scan.targets, isMCP: false)
    }

    func allowedApp(for node: AXUIElement, pid: pid_t) -> NSRunningApplication? {
        #if WIELD_TEST_HOOKS
        if let fixture = Headless.fixturePID, pid != fixture { return nil }
        #endif
        var owner: pid_t = 0
        guard pid > 0, pid != ownPID, AXUIElementGetPid(node, &owner) == .success, owner == pid,
              let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
              let name = app.localizedName, !name.isEmpty, let id = app.bundleIdentifier, !id.isEmpty,
              !SensitiveApps.contains(bundleIdentifier: id, name: name) else { return nil }
        return app
    }

    struct ControlScan {
        fileprivate(set) var controls: [PointControl] = []
        fileprivate(set) var targets: [Int: ActTarget] = [:]
        fileprivate(set) var cut = false
    }

    func scanControls(from root: AXUIElement, app: NSRunningApplication, limit: Int = controlLimit) -> ControlScan {
        let started = ContinuousClock.now
        var scan = ControlScan()
        var pending = [root]
        var visited = 0
        while let node = pending.popLast() {
            guard scan.controls.count < limit, visited < Self.scanNodeLimit,
                  ContinuousClock.now - started < Self.scanTimeBudget else {
                scan.cut = true
                break
            }
            visited += 1
            var owner: pid_t = 0
            guard AXUIElementGetPid(node, &owner) == .success, owner == app.processIdentifier,
                  let role = string(node, kAXRoleAttribute) else {
                scan.cut = true
                break
            }
            if let kind = Self.kind(ofRole: role) {
                let found = describeAction(node, kind: kind, app: app)
                let target = found.description
                let id = scan.controls.count + 1
                scan.controls.append(PointControl(
                    id: id, kind: kind,
                    label: target.label.map { TextFlattening.snippet($0, limit: PointControl.labelLimit) },
                    isSecure: target.isSecure
                ))
                if !target.isSecure { scan.targets[id] = found }
                if kind.takesText || target.isSecure { continue }
            }
            guard canReadText(node) else { continue }
            switch read(node, kAXChildrenAttribute) {
            case .failed: scan.cut = true
            case .none: break
            case let .value(value):
                guard let nodes = value as? [AXUIElement], nodes.count <= Self.scanNodeLimit - visited - pending.count else {
                    scan.cut = true
                    return scan
                }
                pending.append(contentsOf: nodes.reversed())
            }
        }
        return scan
    }

    func protectedTarget(_ node: AXUIElement, kind: PointControl.Kind?, app: NSRunningApplication) -> ActTarget {
        let target = StepTarget(
            appPID: app.processIdentifier, appName: app.localizedName ?? "", bundleIdentifier: app.bundleIdentifier,
            kind: kind, label: nil, isSecure: true, takesText: false, frame: nil, place: .unread
        )
        return ActTarget(description: target, element: AXElementBox(element: node))
    }

    func describeAction(_ node: AXUIElement, kind: PointControl.Kind?, app: NSRunningApplication) -> ActTarget {
        guard canReadText(node) else { return protectedTarget(node, kind: kind, app: app) }
        let labels: [String]
        if let kind {
            guard let found = controlLabels(of: node, kind: kind) else { return protectedTarget(node, kind: kind, app: app) }
            labels = found
        } else {
            labels = []
        }
        let editable = (kind?.takesText ?? true) && isEditable(node)
        guard canReadText(node) else { return protectedTarget(node, kind: kind, app: app) }
        let target = StepTarget(
            appPID: app.processIdentifier, appName: app.localizedName ?? "", bundleIdentifier: app.bundleIdentifier,
            kind: kind, label: labels.first, labels: labels, isSecure: false, takesText: editable,
            frame: frame(of: node), place: place(of: node)
        )
        return ActTarget(description: target, element: AXElementBox(element: node))
    }

    /// A text field's contents never serve as its label. For other controls
    /// judge every label source, including text exposed only by a child.
    private func controlLabels(of node: AXUIElement, kind: PointControl.Kind) -> [String]? {
        let names = kind.takesText
            ? [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute]
            : [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute]
        var labels: [String] = []
        for name in names {
            switch read(node, name) {
            case .failed: return nil
            case .none: break
            case let .value(value):
                if let text = value as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    labels.append(text)
                }
            }
        }
        if !kind.takesText {
            let children = read(node, kAXChildrenAttribute).map { $0 as? [AXUIElement] }
            let child = ChildText.first(in: children, limit: 6, attributes: names) { child, attribute in
                guard let role = self.string(child, kAXRoleAttribute),
                      Self.kind(ofRole: role)?.takesText != true else { return .failed }
                return self.read(child, attribute).map { $0 as? String }
            }
            switch child {
            case .failed: return nil
            case .none: break
            case let .value(text): labels.append(text)
            }
        }
        return labels
    }

    /// Metadata and text are separate calls. No value can be requested in
    /// the call that determines whether this element is secure.
    func read(_ node: AXUIElement, _ attribute: String) -> AttributeRead<CFTypeRef> {
        dispatchPrecondition(condition: .onQueue(queue))
        if attribute != kAXRoleAttribute && attribute != kAXParentAttribute && attribute != kAXChildrenAttribute {
            guard canReadText(node) else { return .failed }
        }
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(node, attribute as CFString, &value) {
        case .success: return value.map { .value($0) } ?? .failed
        case .attributeUnsupported, .noValue: return .none
        default: return .failed
        }
    }

    private static func axElement(_ value: CFTypeRef) -> AXUIElement? {
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func place(of element: AXUIElement) -> StepTarget.Place {
        TargetPlace.place(
            of: element, limit: 100,
            role: { self.read($0, kAXRoleAttribute).map { $0 as? String } },
            parent: { self.read($0, kAXParentAttribute).map(Self.axElement) },
            children: { self.read($0, kAXChildrenAttribute).map { $0 as? [AXUIElement] } },
            page: pageAddress(of:)
        )
    }

    /// The web area's address with no fragment. WebKit reports a URL; a string is taken too.
    private func pageAddress(of webArea: AXUIElement) -> String? {
        switch copy(webArea, kAXURLAttribute) {
        case let url as URL: StepTarget.page(from: url)
        case let text as String: URL(string: text).map(StepTarget.page(from:))
        default: nil
        }
    }

    static func kind(ofRole role: String) -> PointControl.Kind? {
        switch role {
        case kAXButtonRole: .button
        case linkRole: .link
        case kAXCheckBoxRole: .checkBox
        case kAXRadioButtonRole: .radioButton
        case kAXPopUpButtonRole: .popUpButton
        case kAXMenuButtonRole: .menuButton
        case kAXTextFieldRole: .textField
        case kAXTextAreaRole: .textArea
        case kAXComboBoxRole: .comboBox
        default: nil
        }
    }
}
