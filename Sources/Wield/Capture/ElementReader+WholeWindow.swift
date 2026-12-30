import AppKit
import WieldCore

struct WindowScan: Sendable {
    struct Control: Sendable, Equatable {
        let point: PointControl
        let rect: CGRect
    }

    let pid: pid_t
    let bundleID: String
    let appName: String
    let bounds: CGRect
    let controls: [Control]
    let truncated: Bool
    /// Global top-left points. Controls are normalized relative to bounds.
    let secureRects: [CGRect]
    let window: AXElementBox
    fileprivate let focus: AXElementBox?
    var hasFocus: Bool { focus != nil }

    fileprivate func matches(_ other: WindowScan) -> Bool {
        pid == other.pid && bundleID == other.bundleID && appName == other.appName &&
            bounds == other.bounds && secureRects == other.secureRects && controls == other.controls &&
            focus?.element == other.focus?.element && CFEqual(window.element, other.window.element)
    }
}

extension ElementReader {
    /// Classify before asking for a window, menu or any text.
    func activeApplication(pid: pid_t) -> (AXUIElement, NSRunningApplication)? {
        guard focusedAppPID() == pid else { return nil }
        let root = AXUIElementCreateApplication(pid)
        guard let app = allowedApp(for: root, pid: pid), let id = app.bundleIdentifier,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }),
              let name = app.localizedName, !name.allSatisfy(\.isWhitespace) else { return nil }
        AXUIElementSetMessagingTimeout(root, 0.15)
        return (root, app)
    }

    private func scanRoot(_ root: AXUIElement, pid: pid_t) -> AXUIElement? {
        #if WIELD_TEST_HOOKS
        if Headless.fixturePID == pid { return frontWindow(pid: pid) }
        #endif
        return element(root, kAXFocusedWindowAttribute) ?? element(root, kAXMainWindowAttribute)
    }

    func activeWindow(pid: pid_t) -> (AXUIElement, NSRunningApplication, CGRect)? {
        guard let (root, app) = activeApplication(pid: pid),
              let window = scanRoot(root, pid: pid),
              allowedApp(for: window, pid: pid) != nil, let bounds = frame(of: window),
              !bounds.isEmpty, !bounds.isInfinite, bounds.size.width > 0, bounds.size.height > 0,
              [bounds.minX, bounds.minY, bounds.maxX, bounds.maxY].allSatisfy(\.isFinite) else { return nil }
        return (window, app, bounds)
    }

    func captureActiveWindow() async -> WindowScan? {
        await onQueue { self.scanWindow() }
    }

    func stillCurrent(_ scan: WindowScan) async -> Bool {
        await onQueue { self.matchesOnQueue(scan) }
    }

    func matchesOnQueue(_ scan: WindowScan) -> Bool {
        scanWindow()?.matches(scan) == true
    }

    static func windowLabel(_ read: (String) -> String?) -> String? {
        for attribute in [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute] {
            guard let text = read(attribute) else { continue }
            let label = TextFlattening.snippet(text, limit: PointControl.labelLimit)
            if !label.isEmpty { return label }
        }
        return nil
    }

    func scanWindow() -> WindowScan? {
        guard let pid = focusedAppPID(), let (window, app, bounds) = activeWindow(pid: pid),
              let id = app.bundleIdentifier, let name = app.localizedName else { return nil }
        let root = AXUIElementCreateApplication(pid)
        let focus: AXElementBox?
        switch read(root, kAXFocusedUIElementAttribute) {
        case .failed: return nil
        case .none: focus = nil
        case .value:
            guard let element = element(root, kAXFocusedUIElementAttribute),
                  allowedApp(for: element, pid: pid) != nil, canReadText(element) else { return nil }
            focus = AXElementBox(element: element)
        }
        let deadline = ContinuousClock.now + .milliseconds(150)
        var pending = [window]
        var controls: [WindowScan.Control] = []
        var masks: [CGRect] = []
        var visited = 0
        var truncated = false
        while let node = pending.popLast() {
            var owner: pid_t = 0
            guard ContinuousClock.now < deadline, AXUIElementGetPid(node, &owner) == .success, owner == pid,
                  let role = string(node, kAXRoleAttribute) else { return nil }
            visited += 1
            if !canReadText(node) {
                guard string(node, kAXSubroleAttribute) == kAXSecureTextFieldSubrole,
                      let rect = frame(of: node), rect.size.width > 0, rect.size.height > 0,
                      [rect.minX, rect.minY, rect.maxX, rect.maxY].allSatisfy(\.isFinite) else { return nil }
                if rect.intersects(bounds) { masks.append(rect) }
                continue
            }
            if let kind = Self.kind(ofRole: role), let rect = frame(of: node), rect.intersects(bounds) {
                if controls.count < 200 {
                    // Never request value or selected text, including from descendants.
                    let label = Self.windowLabel { attribute in
                        guard case let .value(value) = self.read(node, attribute) else { return nil }
                        return value as? String
                    }
                    let point = PointControl(id: controls.count + 1, kind: kind, label: label)
                    let clipped = rect.intersection(bounds)
                    let normalized = CGRect(x: (clipped.minX - bounds.minX) / bounds.width,
                                            y: (clipped.minY - bounds.minY) / bounds.height,
                                            width: clipped.width / bounds.width, height: clipped.height / bounds.height)
                    controls.append(.init(point: point, rect: normalized))
                } else { truncated = true }
            }
            // Continue collecting masks past the control cap. An incomplete tree cannot authorize pixels.
            switch read(node, kAXChildrenAttribute) {
            case .failed: return nil
            case .none: break
            case .value(let raw):
                guard let children = raw as? [AXUIElement], visited + pending.count + children.count <= 1500 else { return nil }
                pending.append(contentsOf: children.reversed())
            }
        }
        guard ContinuousClock.now < deadline else { return nil }
        return WindowScan(pid: pid, bundleID: id, appName: name, bounds: bounds, controls: controls,
                          truncated: truncated, secureRects: masks, window: AXElementBox(element: window), focus: focus)
    }
}

extension ElementReader {
    /// A scroll must still hit the same app and window, outside every secure field.
    func canScroll(_ point: CGPoint, in scan: WindowScan) async -> Bool {
        await onQueue {
            guard scan.bounds.contains(point), !scan.secureRects.contains(where: { $0.contains(point) }),
                  self.scanWindow()?.matches(scan) == true else { return false }
            var hit: AXUIElement?
            guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
                  let hit, self.allowedApp(for: hit, pid: scan.pid) != nil, self.canReadText(hit),
                  self.element(hit, kAXWindowAttribute) == scan.window.element else { return false }
            return true
        }
    }
}
