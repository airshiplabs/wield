import AppKit
import ApplicationServices
import os
import WieldCore

struct AXElementBox: @unchecked Sendable {
    let element: AXUIElement
}

struct HoverTarget: Sendable {
    let element: AXElementBox
    let pid: pid_t
    let topLeftFrame: CGRect
    let role: String?
    let snippet: String?
    var paragraph: String?
    var pointedIndex: Int?
    var isSelection = false
}

enum HoverResult: Sendable {
    case target(HoverTarget)
    case nothing
    case timedOut
    case superseded
}

final class ElementReader: @unchecked Sendable {
    private struct WindowInfo {
        let pid: pid_t
        let bounds: CGRect
    }

    private static let messagingTimeout: Float = 0.5
    private static let windowListLifetime: Duration = .milliseconds(100)
    private static let textLimit = 4000
    private static let nodeLimit = 400
    private static let depthLimit = 15
    private static let emptyLeafParentLimit = 3
    private static let firstLayerAboveAppWindows = 20
    private static let paragraphSearchRadius = 2000
    private static let paragraphRowTolerance: CGFloat = 6
    private static let snippetLimit = 48
    private static let snippetNodeLimit = 12
    private static let snippetDepthLimit = 4
    private static let siblingFrameLimit = 12

    private let queue = DispatchQueue(label: "com.airshiplabs.wield.element-reader", qos: .userInteractive)
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    private let latestHoverTicket = OSAllocatedUnfairLock(initialState: 0)
    private var appElements: [pid_t: AXUIElement] = [:]
    private var windows: [WindowInfo] = []
    private var windowsReadAt: ContinuousClock.Instant?

    func hover(atTopLeft point: CGPoint) async -> HoverResult {
        let ticket = latestHoverTicket.withLock { latest in
            latest += 1
            return latest
        }
        return await onQueue {
            guard self.latestHoverTicket.withLock({ $0 }) == ticket else { return .superseded }
            #if WIELD_TEST_HOOKS
            let watch = Stopwatch("hover-read", quiet: !Headless.isOn)
            #else
            let watch = Stopwatch("hover-read", quiet: true)
            #endif
            defer { watch.stop() }
            return self.hit(at: point)
        }
    }

    func parent(of target: HoverTarget) async -> HoverTarget? {
        await onQueue {
            if target.paragraph != nil {
                return self.describe(target.element.element, pid: target.pid)
            }
            guard
                let parent = self.element(target.element.element, kAXParentAttribute),
                let described = self.describe(parent, pid: target.pid),
                described.role != kAXApplicationRole
            else { return nil }
            return described
        }
    }

    func ownerPID(atTopLeft point: CGPoint) async -> pid_t? {
        await onQueue { self.window(under: point)?.pid }
    }

    func capture(_ target: HoverTarget) async -> PointContext {
        await onQueue {
            let element = target.element.element
            #if WIELD_TEST_HOOKS
            if Headless.fixturePID == target.pid, target.role == kAXTextFieldRole {
                self.verifyActField(target)
            }
            #endif
            let window = self.element(element, kAXWindowAttribute)
            return PointContext(
                appName: NSRunningApplication(processIdentifier: target.pid)?.localizedName ?? "Unknown app",
                windowTitle: window.flatMap { self.string($0, kAXTitleAttribute) },
                documentURL: window.flatMap { self.string($0, kAXDocumentAttribute) },
                role: self.string(element, kAXRoleDescriptionAttribute) ?? target.role,
                text: self.readableText(of: element, paragraph: target.paragraph)
            )
        }
    }

    func focusedSelection() async -> HoverTarget? {
        await onQueue {
            guard let pid = self.focusedAppPID(), pid != self.ownPID else { return nil }
            guard
                let focused = self.element(self.appElement(for: pid), kAXFocusedUIElementAttribute),
                let selected = self.selectedText(of: focused),
                let text = TextFlattening.flatten([selected], limit: Self.textLimit)
            else { return nil }

            guard let bounds = self.selectionBounds(of: focused) else { return nil }
            return HoverTarget(
                element: AXElementBox(element: focused),
                pid: pid,
                topLeftFrame: bounds,
                role: self.string(focused, kAXRoleAttribute),
                snippet: TextFlattening.snippet(text, limit: 48),
                paragraph: text,
                isSelection: true
            )
        }
    }

    func focusedAppPID() -> pid_t? {
        #if WIELD_TEST_HOOKS
        if let fixture = Headless.fixturePID { return fixture }
        #endif
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, Self.messagingTimeout)
        guard let app = element(systemWide, kAXFocusedApplicationAttribute) else { return nil }
        var pid: pid_t = 0
        return AXUIElementGetPid(app, &pid) == .success ? pid : nil
    }

    // Safari's web area has no AXSelectedText; its selection is only a text-marker range.
    private func selectedText(of element: AXUIElement) -> String? {
        guard canReadText(element) else { return nil }
        if let text = string(element, kAXSelectedTextAttribute) { return text }
        guard let range = copy(element, "AXSelectedTextMarkerRange"), canReadText(element) else { return nil }
        return parameterized(element, "AXStringForTextMarkerRange", range) as? String
    }

    // Chrome answers AXBoundsForRange on a web area with an empty rect, so
    // fall back to the text-marker range that WebKit and Chromium expose.
    private func selectionBounds(of element: AXUIElement) -> CGRect? {
        let byRange = copy(element, kAXSelectedTextRangeAttribute)
            .flatMap { parameterized(element, kAXBoundsForRangeParameterizedAttribute, $0) }
        let byMarker = copy(element, "AXSelectedTextMarkerRange")
            .flatMap { parameterized(element, "AXBoundsForTextMarkerRange", $0) }
        for value in [byRange, byMarker] {
            var bounds = CGRect.zero
            if let value = value.flatMap(axValue), AXValueGetValue(value, .cgRect, &bounds),
               bounds.width > 0, bounds.height > 0 {
                return bounds
            }
        }
        return nil
    }

    func onQueue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    private func hit(at point: CGPoint) -> HoverResult {
        guard let window = window(under: point) else { return .nothing }
        var found: AXUIElement?
        let error = AXUIElementCopyElementAtPosition(
            appElement(for: window.pid),
            Float(point.x),
            Float(point.y),
            &found
        )
        if error == .cannotComplete { return .timedOut }
        guard error == .success, let found, let target = describe(found, pid: window.pid) else {
            return .nothing
        }
        return .target(paragraphTarget(in: target, at: point) ?? containerOfWrappedText(target) ?? target)
    }

    // The frame of text that wraps across lines is its bounding box, which also covers
    // the siblings it wraps around. Outlining that box would show more than the text holds.
    private func containerOfWrappedText(_ target: HoverTarget) -> HoverTarget? {
        guard
            target.role == kAXStaticTextRole,
            let parent = element(target.element.element, kAXParentAttribute)
        else { return nil }
        let siblingFrames = children(of: parent)
            .prefix(Self.siblingFrameLimit)
            .filter { !CFEqual($0, target.element.element) }
            .compactMap(frame)
        guard ScreenGeometry.wrapsAround(target.topLeftFrame, siblings: siblingFrames) else { return nil }
        return describe(parent, pid: target.pid)
    }

    func frame(of element: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard
            let position = copy(element, kAXPositionAttribute).flatMap(axValue),
            AXValueGetValue(position, .cgPoint, &origin),
            let extent = copy(element, kAXSizeAttribute).flatMap(axValue),
            AXValueGetValue(extent, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private func paragraphTarget(in target: HoverTarget, at point: CGPoint) -> HoverTarget? {
        guard target.role == kAXTextAreaRole else { return nil }
        let element = target.element.element
        var location = point
        guard
            let position = AXValueCreate(.cgPoint, &location),
            let hit = range(parameterized(element, kAXRangeForPositionParameterizedAttribute, position)),
            let characterCount = copy(element, kAXNumberOfCharactersAttribute) as? Int,
            characterCount > 0
        else { return nil }

        let searchStart = max(0, hit.location - Self.paragraphSearchRadius)
        let searchEnd = min(characterCount, hit.location + Self.paragraphSearchRadius)
        var search = CFRange(location: searchStart, length: searchEnd - searchStart)
        guard
            let searchValue = AXValueCreate(.cfRange, &search),
            canReadText(element),
            let nearby = parameterized(element, kAXStringForRangeParameterizedAttribute, searchValue) as? NSString,
            nearby.length > 0
        else { return nil }

        let hitInNearby = min(max(hit.location - searchStart, 0), nearby.length - 1)
        let paragraphRange = nearby.paragraphRange(for: NSRange(location: hitInNearby, length: 0))
        let paragraph = nearby.substring(with: paragraphRange)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let paragraphWithLineEnd = nearby.substring(with: paragraphRange) as NSString
        let lineEndLength = paragraphWithLineEnd.length
            - paragraphWithLineEnd.rangeOfCharacter(from: CharacterSet.newlines.inverted, options: .backwards).upperBound
        var absolute = CFRange(
            location: searchStart + paragraphRange.location,
            length: paragraphRange.length - lineEndLength
        )
        var bounds = CGRect.zero
        guard
            !paragraph.isEmpty,
            let absoluteValue = AXValueCreate(.cfRange, &absolute),
            let boundsValue = parameterized(element, kAXBoundsForRangeParameterizedAttribute, absoluteValue)
                .flatMap(axValue),
            AXValueGetValue(boundsValue, .cgRect, &bounds),
            !bounds.intersection(target.topLeftFrame).isEmpty,
            point.y >= bounds.minY - Self.paragraphRowTolerance,
            point.y <= bounds.maxY + Self.paragraphRowTolerance
        else { return nil }

        return HoverTarget(
            element: target.element,
            pid: target.pid,
            topLeftFrame: bounds.intersection(target.topLeftFrame),
            role: target.role,
            snippet: TextFlattening.snippet(paragraph, limit: Self.snippetLimit),
            paragraph: paragraph,
            pointedIndex: hit.location
        )
    }

    private func appElement(for pid: pid_t) -> AXUIElement {
        if let known = appElements[pid] { return known }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, Self.messagingTimeout)
        // Electron builds its accessibility tree only after a client sets this attribute:
        // https://www.electronjs.org/docs/latest/tutorial/accessibility#macos
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        appElements[pid] = app
        return app
    }

    private func window(under point: CGPoint) -> WindowInfo? {
        let now = ContinuousClock.now
        if windowsReadAt.map({ now - $0 > Self.windowListLifetime }) ?? true {
            windows = readWindows()
            windowsReadAt = now
        }
        return windows.first { $0.bounds.contains(point) }
    }

    private func readWindows() -> [WindowInfo] {
        #if WIELD_TEST_HOOKS
        if let fixture = Headless.fixturePID { return windowsBeneathWallpaper(of: fixture) }
        #endif
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { info in
            guard
                let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                let layer = info[kCGWindowLayer as String] as? Int,
                (0..<Self.firstLayerAboveAppWindows).contains(layer),
                OwnWindows.isPointable(ownerPID: pid, ownPID: ownPID, layer: layer),
                let alpha = info[kCGWindowAlpha as String] as? Double,
                alpha > 0.01,
                let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { return nil }
            return WindowInfo(pid: pid, bounds: bounds)
        }
    }

    private func describe(_ element: AXUIElement, pid: pid_t) -> HoverTarget? {
        let names = [kAXRoleAttribute, kAXPositionAttribute, kAXSizeAttribute]
        var raw: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(
            element,
            names as CFArray,
            AXCopyMultipleAttributeOptions(rawValue: 0),
            &raw
        )
        guard error == .success, let values = raw as? [Any], values.count == names.count else {
            return nil
        }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard
            let position = axValue(values[1]), AXValueGetValue(position, .cgPoint, &origin),
            let extent = axValue(values[2]), AXValueGetValue(extent, .cgSize, &size),
            size.width > 0, size.height > 0
        else { return nil }
        var fragments: [String] = []
        var visited = 0
        collectSnippetFragments(from: element, depth: 0, visited: &visited, into: &fragments)
        return HoverTarget(
            element: AXElementBox(element: element),
            pid: pid,
            topLeftFrame: CGRect(origin: origin, size: size),
            role: values[0] as? String,
            snippet: TextFlattening.snippet(joining: fragments, limit: Self.snippetLimit)
        )
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        copy(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private func collectSnippetFragments(
        from element: AXUIElement,
        depth: Int,
        visited: inout Int,
        into fragments: inout [String]
    ) {
        guard
            depth <= Self.snippetDepthLimit,
            visited < Self.snippetNodeLimit,
            fragments.reduce(0, { $0 + $1.count }) < Self.snippetLimit * 2
        else { return }
        if depth > 0 { visited += 1 }
        guard canReadText(element) else { return }
        for attribute in [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute] {
            guard let text = string(element, attribute), !text.allSatisfy(\.isWhitespace) else { continue }
            fragments.append(text)
            if depth > 0 || TextFlattening.hasWords(text) { return }
            break
        }
        for child in children(of: element) {
            collectSnippetFragments(from: child, depth: depth + 1, visited: &visited, into: &fragments)
        }
    }

    private func readableText(of element: AXUIElement, paragraph: String?) -> String? {
        guard canReadText(element) else { return nil }
        if let paragraph { return paragraph }
        if let selected = string(element, kAXSelectedTextAttribute), !selected.isEmpty {
            return TextFlattening.flatten([selected], limit: Self.textLimit)
        }
        var current = element
        for _ in 0...Self.emptyLeafParentLimit {
            var fragments: [String] = []
            var visited = 0
            // Never substitute a parent's text for a field we couldn't read.
            guard collectText(from: current, depth: 0, visited: &visited, into: &fragments) else { return nil }
            if let text = TextFlattening.flatten(fragments, limit: Self.textLimit) { return text }
            guard
                let parent = self.element(current, kAXParentAttribute),
                string(parent, kAXRoleAttribute) != kAXWindowRole,
                string(parent, kAXRoleAttribute) != kAXApplicationRole
            else { return nil }
            current = parent
        }
        return nil
    }

    private func collectText(
        from element: AXUIElement,
        depth: Int,
        visited: inout Int,
        into fragments: inout [String]
    ) -> Bool {
        guard depth <= Self.depthLimit, visited < Self.nodeLimit else { return false }
        visited += 1
        guard canReadText(element) else { return false }
        let value = string(element, kAXValueAttribute)
        if let title = string(element, kAXTitleAttribute) { fragments.append(title) }
        if let value { fragments.append(value) }
        if let description = string(element, kAXDescriptionAttribute) { fragments.append(description) }
        for child in children(of: element) {
            _ = collectText(from: child, depth: depth + 1, visited: &visited, into: &fragments)
        }
        return true
    }

    // Recheck each time. A field can become secure between hover and capture.
    func canReadText(_ element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let subrole: SecureFieldGate.Subrole = switch AXUIElementCopyAttributeValue(
            element, kAXSubroleAttribute as CFString, &value
        ) {
        case .success: .reported(value as? String)
        case .noValue, .attributeUnsupported: .absent
        default: .failed
        }
        return SecureFieldGate.allowsText(subrole: subrole, role: string(element, kAXRoleAttribute))
    }

    func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private func parameterized(
        _ element: AXUIElement,
        _ attribute: String,
        _ parameter: CFTypeRef
    ) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            attribute as CFString,
            parameter,
            &value
        )
        return error == .success ? value : nil
    }

    private func range(_ value: CFTypeRef?) -> CFRange? {
        var result = CFRange()
        guard let value, let boxed = axValue(value), AXValueGetValue(boxed, .cfRange, &result) else {
            return nil
        }
        return result
    }

    func string(_ element: AXUIElement, _ attribute: String) -> String? {
        copy(element, attribute) as? String
    }

    func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copy(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    private func axValue(_ value: Any) -> AXValue? {
        let reference = value as CFTypeRef
        guard CFGetTypeID(reference) == AXValueGetTypeID() else { return nil }
        return (reference as! AXValue)
    }
}

#if WIELD_TEST_HOOKS
extension ElementReader {
    private func windowsBeneathWallpaper(of fixture: pid_t) -> [WindowInfo] {
        let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard
                info[kCGWindowOwnerPID as String] as? pid_t == fixture,
                let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { return nil }
            return WindowInfo(pid: fixture, bounds: bounds)
        }
    }
}
#endif

// MARK: - Act discovery. All AX handles stay on the reader queue.

struct ActCapture: Sendable {
    let context: PointContext
    let pid: pid_t
    fileprivate let app: NSRunningApplication
    fileprivate let edit: EditTarget?
    fileprivate let controls: [Int: ActTarget]
}

struct ActTarget: Sendable {
    let description: StepTarget
    fileprivate let element: AXElementBox
}

private struct EditTarget: Sendable {
    let element: AXElementBox
    let range: NSRange
    let original: String
    let snapshot: FieldSnapshot
}

extension ElementReader {
    private static let editAncestorLimit = 3
    private static let paragraphReadRadius = 2 * textLimit
    private static let controlLimit = 100
    private static let scanNodeLimit = 1500
    private static let scanTimeBudget: Duration = .milliseconds(300)
    private static let linkRole = "AXLink"

    func captureForActions(_ target: HoverTarget) async -> ActCapture? {
        await onQueue { self.actionCapture(target) }
    }

    private func actionCapture(_ target: HoverTarget) -> ActCapture? {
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
        return ActCapture(context: context, pid: target.pid, app: app, edit: edit, controls: scan.targets)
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

    private struct ControlScan {
        var controls: [PointControl] = []
        var targets: [Int: ActTarget] = [:]
        var cut = false
    }

    private func scanControls(from root: AXUIElement, app: NSRunningApplication, limit: Int = controlLimit) -> ControlScan {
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

    private func protectedTarget(_ node: AXUIElement, kind: PointControl.Kind?, app: NSRunningApplication) -> ActTarget {
        let target = StepTarget(
            appPID: app.processIdentifier, appName: app.localizedName ?? "", bundleIdentifier: app.bundleIdentifier,
            kind: kind, label: nil, isSecure: true, takesText: false, frame: nil, place: .unread
        )
        return ActTarget(description: target, element: AXElementBox(element: node))
    }

    private func describeAction(_ node: AXUIElement, kind: PointControl.Kind?, app: NSRunningApplication) -> ActTarget {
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

    private enum EditFinding {
        case range(EditTarget)
        case tooLong
        case notEditable
    }

    private func findEdit(for target: HoverTarget) -> EditFinding {
        let pointed = target.element.element
        guard let element = editableElement(from: pointed), canReadText(element),
              let count = (copy(element, kAXNumberOfCharactersAttribute) as? Int) ?? fieldValue(element)?.utf16.count,
              count >= 0, count <= Int(Int32.max), canReadText(element) else {
            return .notEditable
        }
        let paragraph = CFEqual(element, pointed)
            ? target.pointedIndex.flatMap { self.paragraph(around: $0, in: element, valueLength: count) }
            : nil
        let selection = selectionRange(element, length: count).flatMap { $0.length > 0 ? $0 : nil }
        guard target.pointedIndex == nil || paragraph != nil, !target.isSelection || selection != nil else {
            return .notEditable
        }

        let editRange: NSRange
        switch (paragraph, selection) {
        case let (nil, selected?):
            editRange = selected
        case let (.range(found)?, selected?) where NSIntersectionRange(found, selected).length > 0,
             let (.cut(found)?, selected?) where NSIntersectionRange(found, selected).length > 0:
            editRange = selected
        case let (.range(found)?, _):
            editRange = found
        case (.cut?, _):
            return .tooLong
        case (nil, nil):
            guard count <= Self.textLimit else { return .tooLong }
            editRange = NSRange(location: 0, length: count)
        }

        guard editRange.length <= Self.textLimit else { return .tooLong }
        let around = FieldSnapshot.readRange(around: editRange, fieldLength: count)
        guard
            let read = text(of: element, in: around),
            let snapshot = FieldSnapshot(read: read, in: around, around: editRange, fieldLength: count),
            let text = snapshot.text(in: editRange)
        else { return .notEditable }
        let trimmed = TextFlattening.trimmedRange(text, location: editRange.location)
        let length = trimmed.text.utf16.count
        guard length <= Self.textLimit else { return .tooLong }
        return .range(EditTarget(
            element: AXElementBox(element: element),
            range: NSRange(location: trimmed.location, length: length),
            original: trimmed.text,
            snapshot: snapshot
        ))
    }

    private func paragraph(around index: Int, in element: AXUIElement, valueLength: Int) -> EditRange.Paragraph? {
        let start = max(0, index - Self.paragraphReadRadius)
        let end = min(valueLength, index + Self.paragraphReadRadius)
        guard end > start, let read = text(of: element, in: NSRange(location: start, length: end - start)) else {
            return nil
        }
        return EditRange.paragraph(around: index, in: read, textStart: start, valueLength: valueLength)
    }

    private func editableElement(from pointed: AXUIElement) -> AXUIElement? {
        var current = pointed
        for _ in 0...Self.editAncestorLimit {
            guard canReadText(current) else { return nil }
            if isEditable(current) { return current }
            guard
                let parent = element(current, kAXParentAttribute),
                string(parent, kAXRoleAttribute) != kAXWindowRole,
                string(parent, kAXRoleAttribute) != kAXApplicationRole
            else { return nil }
            current = parent
        }
        return nil
    }

    /// A field whose subrole Wield could not read is not editable here, since it could be a
    /// password field.
    private func isEditable(_ element: AXUIElement) -> Bool {
        canReadText(element) && (isSettable(element, kAXValueAttribute) || isSettable(element, kAXSelectedTextAttribute))
    }

    private func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success
            && settable.boolValue
    }

    private func text(of element: AXUIElement, in range: NSRange) -> String? {
        var wanted = CFRange(location: range.location, length: range.length)
        if
            canReadText(element), let wantedValue = AXValueCreate(.cfRange, &wanted),
            let text = parameterized(element, kAXStringForRangeParameterizedAttribute, wantedValue) as? String
        {
            return text
        }
        guard let value = fieldValue(element) as NSString?, NSMaxRange(range) <= value.length else {
            return nil
        }
        return value.substring(with: range)
    }

    private func fieldValue(_ node: AXUIElement) -> String? {
        guard case let .value(value) = read(node, kAXValueAttribute) else { return nil }
        return value as? String
    }

    private func selectionRange(_ node: AXUIElement, length: Int) -> NSRange? {
        guard canReadText(node), let found = range(copy(node, kAXSelectedTextRangeAttribute)),
              found.location >= 0, found.location <= length,
              found.length >= 0, found.length <= length - found.location else { return nil }
        return NSRange(location: found.location, length: found.length)
    }

    #if WIELD_TEST_HOOKS
    /// Exercise Act reads on the same fixture fields as the secure-read detector,
    /// without enabling any actions or sending the extra data to the model.
    private func verifyActField(_ target: HoverTarget) {
        let node = target.element.element
        guard let app = allowedApp(for: node, pid: target.pid) else { preconditionFailure("Missing fixture app") }
        let secure = string(node, kAXSubroleAttribute) == kAXSecureTextFieldSubrole
        let found = describeAction(node, kind: .textField, app: app).description
        let scan = scanControls(from: node, app: app)
        let captured = actionCapture(target)
        precondition(found.isSecure == secure && scan.controls.first?.isSecure == secure)
        if secure {
            precondition(found.labels.isEmpty && scan.targets.isEmpty && captured == nil && fieldValue(node) == nil)
        } else {
            guard let captured, let snapshot = captured.edit?.snapshot, let value = fieldValue(node) else {
                preconditionFailure("Missing ordinary field snapshot")
            }
            precondition(snapshot.isHeld(by: value))
            precondition(describeAction(node, kind: nil, app: app).description.takesText)
            precondition(unchanged(describeAction(node, kind: .textField, app: app), step: .replace(text: ""), in: captured))
        }
        Log.app.notice("act-field checked secure=\(secure, privacy: .public)")
    }
    #endif
}

// MARK: - Step reads and verified Accessibility writes

extension ElementReader {
    func readTarget(for step: ActionStep, in capture: ActCapture) async -> ActTarget? {
        await onQueue { self.stepTarget(step, in: capture) }
    }

    private func stepTarget(_ step: ActionStep, in capture: ActCapture) -> ActTarget? {
        dispatchPrecondition(condition: .onQueue(queue))
        let pid = capture.pid
        guard !capture.app.isTerminated else { return nil }
        let node: AXUIElement
        var scanned: StepTarget?
        switch step {
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .look: return nil
        case .replace:
            guard let edit = capture.edit else { return nil }
            node = edit.element.element
        case let .press(id), let .type(_, id?):
            guard capture.context.actions.canTarget(control: id), let saved = capture.controls[id] else { return nil }
            node = saved.element.element
            scanned = saved.description
        case .key, .type(_, nil):
            guard focusedAppPID() == pid,
                  let focus = element(appElement(for: pid), kAXFocusedUIElementAttribute) else { return nil }
            node = focus
        case let .click(point), let .scroll(point, _), let .typeAt(_, point):
            guard point.x.isFinite, point.y.isFinite else { return nil }
            var hit: AXUIElement?
            let root: AXUIElement
            #if WIELD_TEST_HOOKS
            if let fixture = Headless.fixturePID {
                guard pid == fixture else { return nil }
                root = appElement(for: fixture)
            } else {
                root = AXUIElementCreateSystemWide()
            }
            #else
            root = AXUIElementCreateSystemWide()
            #endif
            AXUIElementSetMessagingTimeout(root, Self.messagingTimeout)
            guard AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &hit) == .success,
                  let hit else { return nil }
            node = hit
        }
        guard let app = allowedApp(for: node, pid: pid), app == capture.app else { return nil }
        var current = node
        for depth in 0...Self.editAncestorLimit {
            guard canReadText(current), let role = string(current, kAXRoleAttribute) else {
                return protectedTarget(current, kind: nil, app: app)
            }
            if let kind = Self.kind(ofRole: role) {
                let found = describeAction(current, kind: kind, app: app)
                if let scanned, !found.description.isSecure, found.description != scanned { return nil }
                return found
            }
            guard scanned == nil, depth < Self.editAncestorLimit,
                  role != kAXWindowRole, role != kAXApplicationRole,
                  let parent = element(current, kAXParentAttribute),
                  allowedApp(for: parent, pid: pid) != nil else { break }
            current = parent
        }
        guard scanned == nil else { return nil }
        return describeAction(node, kind: nil, app: app)
    }

    /// Compare AX identity on the queue as well as all the fields the user saw.
    fileprivate func matches(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) async -> Bool {
        await onQueue { self.unchanged(judged, step: step, in: capture) }
    }

    private func unchanged(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) -> Bool {
        guard let fresh = stepTarget(step, in: capture), !fresh.description.isSecure,
              fresh.description == judged.description else { return false }
        return CFEqual(fresh.element.element, judged.element.element)
    }

    private func matchesAfterMove(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) async -> Bool {
        await onQueue {
            guard let fresh = self.stepTarget(step, in: capture), !fresh.description.isSecure else { return false }
            let same = CFEqual(judged.element.element, fresh.element.element)
            return same && judged.description.matchesAfterPointerArrived(fresh.description, sameElement: same)
        }
    }

    /// An approved click can open a field. Bind the first such field for
    /// the rest of the text, even if another field appears at the same point.
    private func typingTarget(_ expected: ActTarget, at point: CGPoint, in capture: ActCapture) async -> ActTarget? {
        await onQueue {
            guard let fresh = self.stepTarget(.type(text: "", control: nil), in: capture),
                  !fresh.description.isSecure else { return nil }
            let same = CFEqual(expected.element.element, fresh.element.element)
            guard (same || !expected.description.takesText),
                  expected.description.typeAtMayType(into: fresh.description, sameElement: same, at: point)
            else { return nil }
            return fresh
        }
    }

    /// A queued closure is no longer in the Swift task. Forward cancellation
    /// explicitly and check it again immediately before every mutation.
    fileprivate func applyAX(_ step: ActionStep, to judged: ActTarget, in capture: ActCapture) async -> StepResult {
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        return await withTaskCancellationHandler {
            await onQueue {
                let node = judged.element.element
                let stopped = { cancelled.withLock { $0 } }
                guard Desktop.allowsLiveInput, !stopped(), self.unchanged(judged, step: step, in: capture),
                      self.copy(node, kAXEnabledAttribute) as? Bool == true else {
                    return .failed(reason: "The control changed or is unavailable.")
                }
                switch step {
                case .press:
                    guard self.canReadText(node), !stopped(),
                          AXUIElementPerformAction(node, kAXPressAction as CFString) == .success else {
                        return .failed(reason: "Wield could not press the control.")
                    }
                    return .done(via: .accessibility)
                case let .replace(text):
                    guard let edit = capture.edit, CFEqual(edit.element.element, node) else {
                        return .failed(reason: "The edit target changed.")
                    }
                    return self.write(text, in: node, edit: edit, stopped: stopped)
                case let .type(text, _):
                    return self.write(text, in: node, edit: nil, stopped: stopped)
                default: return .failed(reason: "This step does not use Accessibility.")
                }
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
    }

    private func write(_ text: String, in node: AXUIElement, edit: EditTarget?, stopped: () -> Bool) -> StepResult {
        let changed = StepResult.failed(reason: "The field changed or cannot be edited.")
        guard isEditable(node), let before = fieldValue(node),
              let range = edit?.range ?? selectionRange(node, length: before.utf16.count),
              edit?.snapshot.isHeld(by: before) ?? true,
              Range(range, in: before) != nil else { return changed }

        // Choose one write path. An app can apply a successful write late, so
        // never follow an uncertain result with a second write.
        let attribute: String
        let replacement: String
        if isSettable(node, kAXSelectedTextAttribute) {
            if edit != nil {
                var desired = CFRange(location: range.location, length: range.length)
                guard let boxed = AXValueCreate(.cfRange, &desired), canReadText(node), !stopped(),
                      AXUIElementSetAttributeValue(node, kAXSelectedTextRangeAttribute as CFString, boxed) == .success
                else { return changed }
            }
            guard selectionRange(node, length: before.utf16.count) == range else { return changed }
            attribute = kAXSelectedTextAttribute
            replacement = text
        } else {
            guard isSettable(node, kAXValueAttribute) else { return changed }
            attribute = kAXValueAttribute
            replacement = (before as NSString).replacingCharacters(in: range, with: text)
        }
        guard let live = fieldValue(node), live.utf16.elementsEqual(before.utf16),
              canReadText(node), !stopped() else { return changed }
        guard AXUIElementSetAttributeValue(node, attribute as CFString, replacement as CFString) == .success,
              let after = fieldValue(node),
              WriteVerdict.compare(before: before, after: after, write: range, text: text) == .applied else {
            return .failed(reason: "Wield could not verify the edit. Check the field before trying again.")
        }
        return .done(via: .accessibility)
    }
}

extension ElementReader {
    /// The caller runs TaskLoop.judge and handles any required physical approval.
    /// Supply the exact step and target from that decision. A changed target
    /// stops the step, even if the new control has the same visible label.
    @MainActor
    func perform(
        _ step: ActionStep, in capture: ActCapture, judged: ActTarget,
        authorize: (ActionStep, StepTarget, StepTarget?) async -> Bool
    ) async -> StepResult {
        let stopped = StepResult.failed(reason: "The step stopped or the target changed.")
        guard Desktop.allowsLiveInput, !Task.isCancelled, !judged.description.isSecure else { return stopped }
        let fresh = await readTarget(for: step, in: capture)
        guard !Task.isCancelled, await authorize(step, judged.description, fresh?.description),
              fresh?.description == judged.description, !Task.isCancelled,
              await matches(judged, step: step, in: capture), !Task.isCancelled else { return stopped }

        do {
            switch step {
            case .openApp, .focusApp, .menu, .windowLayout, .annotate: return stopped
            case .press, .type, .replace:
                return await applyAX(step, to: judged, in: capture)
            case .look:
                return .failed(reason: "A look requires a new screenshot.")
            case let .key(key, modifiers):
                guard try await InputPoster.press(key, modifiers: modifiers, into: capture.pid) == nil else { return stopped }
                return .done(via: .keyboard)
            case let .click(point), let .scroll(point, _), let .typeAt(_, point):
                guard try await InputPoster.move(to: point) == nil else { return stopped }
                let reread = await Reread.untilMatch(
                    attempts: 3,
                    read: { await self.matchesAfterMove(judged, step: step, in: capture) },
                    matches: { $0 }, stops: { _ in false }, isCancelled: { Task.isCancelled },
                    pause: { try? await Task.sleep(for: .milliseconds(100)) }
                )
                guard case .matched = reread, !Task.isCancelled else { return stopped }
                if case let .scroll(_, lines) = step {
                    guard try await InputPoster.scroll(at: point, lines: lines) == nil else { return stopped }
                    return .done(via: .pointer)
                }
                guard try await InputPoster.click(at: point) == nil else { return stopped }
                guard case let .typeAt(text, _) = step else { return .done(via: .pointer) }
                var expected = judged
                let result = try await InputPoster.type(text, into: capture.pid) {
                    guard let field = await self.typingTarget(expected, at: point, in: capture) else { return false }
                    expected = field
                    return true
                }
                switch result.stop {
                case .cancelled, .wieldHasKeys: return .interrupted(typed: result.typed, of: text.count)
                case nil: return .done(via: .keyboard)
                }
            }
        } catch {
            return .failed(reason: error.reason)
        }
    }
}

// MARK: - MCP window and registered controls

struct MCPWindow: Sendable {
    let capture: ActCapture
    let bundle: String
    let bounds: CGRect
    let controls: [PointControl]
    let cut: Bool
    fileprivate let window: AXElementBox
}

extension ElementReader {
    private func frontWindow(pid: pid_t) -> AXUIElement? {
        guard focusedAppPID() == pid else { return nil }
        let app = appElement(for: pid)
        #if WIELD_TEST_HOOKS
        if Headless.fixturePID == pid {
            return (copy(app, kAXWindowsAttribute) as? [AXUIElement])?.first
        }
        #endif
        return element(app, kAXFocusedWindowAttribute)
    }

    private func current(_ view: MCPWindow) -> Bool {
        guard !view.capture.app.isTerminated, let window = frontWindow(pid: view.capture.pid),
              CFEqual(window, view.window.element), frame(of: window) == view.bounds,
              allowedApp(for: window, pid: view.capture.pid) == view.capture.app else { return false }
        return true
    }

    func stillFront(_ view: MCPWindow) async -> Bool {
        await onQueue { self.current(view) }
    }

    func sameWindow(_ previous: MCPWindow, _ fresh: MCPWindow) async -> Bool {
        await onQueue {
            previous.capture.pid == fresh.capture.pid && previous.bundle == fresh.bundle
                && !previous.capture.app.isTerminated && previous.bounds == fresh.bounds
                && CFEqual(previous.window.element, fresh.window.element)
        }
    }

    func mcpWindow(pid: pid_t, bundle: String, title: String?, limit: Int) async -> MCPWindow? {
        await onQueue {
            guard let window = self.frontWindow(pid: pid),
                  let app = self.allowedApp(for: window, pid: pid), app.bundleIdentifier == bundle,
                  let name = app.localizedName, self.canReadText(window),
                  let bounds = self.frame(of: window), Screenshotter.validWindowBounds(bounds) else { return nil }
            let actual = self.string(window, kAXTitleAttribute)
            guard title == nil || title == actual else { return nil }
            let scan = self.scanControls(from: window, app: app, limit: limit)
            let context = PointContext(appName: name, windowTitle: actual,
                actions: .element(text: .readOnly, controls: scan.controls, listCut: scan.cut))
            let capture = ActCapture(context: context, pid: pid, app: app, edit: nil, controls: scan.targets)
            let view = MCPWindow(capture: capture, bundle: bundle, bounds: bounds,
                                 controls: scan.controls, cut: scan.cut, window: AXElementBox(element: window))
            return self.current(view) ? view : nil
        }
    }

    /// The AX handle must still belong to this window, even for a key or
    /// scroll whose target was found through focus or hit-testing.
    private func matchesWindow(_ target: ActTarget, _ view: MCPWindow) -> Bool {
        let node = target.element.element
        guard let window = element(node, kAXWindowAttribute) ?? (CFEqual(node, view.window.element) ? node : nil)
        else { return false }
        return CFEqual(window, view.window.element) && current(view)
    }

    func mcpMatches(_ target: ActTarget, step: ActionStep, view: MCPWindow) async -> Bool {
        await onQueue {
            self.unchanged(target, step: step, in: view.capture) && self.matchesWindow(target, view)
        }
    }

    /// Read a checkbox's state without ever using the value of a text field.
    private func state(_ node: AXUIElement) -> String? {
        guard case let .value(value) = read(node, kAXValueAttribute) else { return nil }
        return (value as? NSNumber)?.stringValue ?? value as? String
    }

    enum Mutation: Sendable {
        case click, select(String), type(String, replace: Bool, submit: Bool)

        var submits: Bool {
            if case let .type(_, _, submit) = self { return submit }
            return false
        }
    }

    func mutate(_ mutation: Mutation, step: ActionStep, target: ActTarget, view: MCPWindow,
                authorized: @escaping @Sendable () -> Bool) async -> Bool {
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        let applied = await withTaskCancellationHandler {
            await onQueue {
                let node = target.element.element
                let stopped = {
                    guard !cancelled.withLock({ $0 }), self.matchesWindow(target, view) else { return true }
                    if mutation.submits,
                       !self.unchanged(target, step: .key(.return, modifiers: []), in: view.capture) { return true }
                    return !authorized() || !self.canReadText(node) || cancelled.withLock { $0 }
                }
                guard !stopped(), self.unchanged(target, step: step, in: view.capture),
                      self.copy(node, kAXEnabledAttribute) as? Bool == true else { return false }
                switch mutation {
                case let .type(text, replace, _):
                    guard target.description.takesText else { return false }
                    var edit: EditTarget?
                    if replace {
                        guard let old = self.fieldValue(node), old.utf16.count <= Self.textLimit else { return false }
                        let range = NSRange(location: 0, length: old.utf16.count)
                        guard let snapshot = FieldSnapshot(of: old, around: range) else { return false }
                        edit = EditTarget(element: target.element, range: range, original: old, snapshot: snapshot)
                    }
                    return self.write(text, in: node, edit: edit, stopped: stopped) == .done(via: .accessibility)
                case let .select(option):
                    guard target.description.kind == .popUpButton else { return false }
                    return self.pressMenuItem(option, in: node, view: view, stopped: stopped)
                case .click:
                    guard let kind = target.description.kind, kind != .popUpButton, kind != .menuButton,
                          !kind.takesText else { return false }
                    let toggle = kind == .checkBox || kind == .radioButton
                    let before = toggle ? self.state(node) : nil
                    guard !stopped(), self.canReadText(node),
                          AXUIElementPerformAction(node, kAXPressAction as CFString) == .success else { return false }
                    // A button can resize or dismiss its window. AXPress confirms dispatch.
                    // Only toggles expose a state to compare. Never retry an uncertain press.
                    guard self.current(view) else { return true }
                    guard self.canReadText(node) else { return false }
                    guard toggle else { return true }
                    guard let before, let after = self.state(node) else { return false }
                    return before != after
                }
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
        guard applied, case let .select(option) = mutation else { return applied }
        // AppKit can deliver the menu action on the next run loop. Only repeat
        // the read, and stop if the control, window or authorization is lost.
        let result = await Reread.untilMatch(
            attempts: 5,
            read: { () async -> String? in
                await self.onQueue {
                    guard authorized(), self.matchesWindow(target, view),
                          self.string(target.element.element, kAXRoleAttribute) == kAXPopUpButtonRole else { return nil }
                    return self.state(target.element.element)
                }
            },
            matches: { $0 == option }, stops: { $0 == nil }, isCancelled: { Task.isCancelled },
            pause: { try? await Task.sleep(for: .milliseconds(50)) }
        )
        guard case .matched = result else { return false }
        return !Task.isCancelled && authorized()
    }

    private func pressMenuItem(_ option: String, in popup: AXUIElement, view: MCPWindow, stopped: () -> Bool) -> Bool {
        func menu() -> AXUIElement? {
            children(of: popup).first { string($0, kAXRoleAttribute) == kAXMenuRole && canReadText($0) }
        }
        if menu() == nil {
            // A native menu can keep AXPress in a nested run loop. Limit
            // the request, then inspect the menu even after a timeout.
            guard Desktop.allowsLiveInput, !stopped(), canReadText(popup),
                  AXUIElementSetMessagingTimeout(popup, 0.2) == .success else { return false }
            defer { AXUIElementSetMessagingTimeout(popup, Self.messagingTimeout) }
            let opened = AXUIElementPerformAction(popup, kAXShowMenuAction as CFString)
            guard opened == .success || opened == .cannotComplete else { return false }
        }
        guard let menu = menu(), canReadText(popup) else { return false }
        let items = children(of: menu)
        guard items.count <= 250 else { return false }
        let matches = items.filter { item in
            guard allowedApp(for: item, pid: view.capture.pid) == view.capture.app,
                  string(item, kAXRoleAttribute) == kAXMenuItemRole,
                  case let .value(title) = read(item, kAXTitleAttribute) else { return false }
            return title as? String == option
        }
        guard matches.count == 1, let item = matches.first, !stopped(),
              canReadText(popup), canReadText(item), string(item, kAXTitleAttribute) == option else { return false }
        return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
    }
}
