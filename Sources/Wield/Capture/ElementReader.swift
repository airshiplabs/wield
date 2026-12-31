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

    static let messagingTimeout: Float = 0.5
    private static let windowListLifetime: Duration = .milliseconds(100)
    static let textLimit = 4000
    private static let firstLayerAboveAppWindows = 20
    private static let paragraphSearchRadius = 2000
    private static let paragraphRowTolerance: CGFloat = 6
    static let snippetLimit = 48
    private static let siblingFrameLimit = 12

    let queue = DispatchQueue(label: "com.airshiplabs.wield.element-reader", qos: .userInteractive)
    let ownPID = ProcessInfo.processInfo.processIdentifier
    /// Process that owns an accessibility element. Tests replace this to avoid live AX.
    var pidOf: @Sendable (AXUIElement) -> pid_t? = { node in
        var owner: pid_t = 0
        return AXUIElementGetPid(node, &owner) == .success ? owner : nil
    }
    /// When set, capture returns these details after the pid check succeeds.
    var capturedDetails: (@Sendable (HoverTarget) -> PointContext)?
    /// When set, look uses this window instead of reading the live app.
    var suppliedMCPWindow: (@Sendable (pid_t, String) -> MCPWindow?)?
    /// When set, look uses this front-window check instead of live AX.
    var suppliedStillFront: (@Sendable (MCPWindow) -> Bool)?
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
            guard let app = self.allowedApp(for: element, pid: target.pid),
                  let appName = app.localizedName else {
                return PointContext(appName: NSRunningApplication(processIdentifier: target.pid)?.localizedName ?? "Unknown app")
            }
            if let capturedDetails = self.capturedDetails {
                var details = capturedDetails(target)
                details.appName = appName
                return details
            }
            let window = self.element(element, kAXWindowAttribute)
            return PointContext(
                appName: appName,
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

    func appElement(for pid: pid_t) -> AXUIElement {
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
