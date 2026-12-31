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
    let focus: AXElementBox?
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
        if scanWindow()?.matches(scan) == true { return true }
        return scanStoredWindow(scan)?.matches(scan) == true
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
        return scanTree(window: window, pid: pid, bundleID: id, appName: name, bounds: bounds, focus: focus)
    }

    /// Scan the window that owns a pointed element, including when a secure field is focused.
    func scanWindow(owning target: HoverTarget) async -> WindowScan? {
        await onQueue { self.scanOwningWindow(target) }
    }

    func scanWindow(pid: pid_t, bounds: CGRect) async -> WindowScan? {
        await onQueue { self.scanWindow(pid: pid, matching: bounds) }
    }

    func listedWindows(intersecting region: CGRect) -> [ListedWindow] {
        listedOnScreenWindows().filter { region.intersects($0.bounds) }
    }

    func regionHasUnknownOwner(intersecting region: CGRect) -> Bool {
        unknownOwnerWindows().contains { region.intersects($0) }
    }

    private func scanOwningWindow(_ target: HoverTarget) -> WindowScan? {
        let element = target.element.element
        guard let app = allowedApp(for: element, pid: target.pid),
              let id = app.bundleIdentifier, let name = app.localizedName else { return nil }
        let window = self.element(element, kAXWindowAttribute)
            ?? (string(element, kAXRoleAttribute) == kAXWindowRole ? element : nil)
        guard let window, allowedApp(for: window, pid: target.pid) != nil,
              let bounds = frame(of: window), Screenshotter.validWindowBounds(bounds) else { return nil }
        return scanTree(window: window, pid: target.pid, bundleID: id, appName: name, bounds: bounds, focus: nil)
    }

    private func scanWindow(pid: pid_t, matching bounds: CGRect) -> WindowScan? {
        let root = appElement(for: pid)
        guard let app = allowedApp(for: root, pid: pid),
              let id = app.bundleIdentifier, let name = app.localizedName,
              let windows = copy(root, kAXWindowsAttribute) as? [AXUIElement] else { return nil }
        let matches = windows.filter { window in
            allowedApp(for: window, pid: pid) != nil && frame(of: window) == bounds
        }
        guard matches.count == 1, let window = matches.first else { return nil }
        return scanTree(window: window, pid: pid, bundleID: id, appName: name, bounds: bounds, focus: nil)
    }

    private func scanStoredWindow(_ scan: WindowScan) -> WindowScan? {
        let window = scan.window.element
        guard allowedApp(for: window, pid: scan.pid) != nil,
              let bounds = frame(of: window), bounds == scan.bounds else { return nil }
        return scanTree(window: window, pid: scan.pid, bundleID: scan.bundleID, appName: scan.appName,
                        bounds: bounds, focus: scan.focus)
    }

    private func scanTree(window: AXUIElement, pid: pid_t, bundleID: String, appName: String,
                          bounds: CGRect, focus: AXElementBox?) -> WindowScan? {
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
        return WindowScan(pid: pid, bundleID: bundleID, appName: appName, bounds: bounds, controls: controls,
                          truncated: truncated, secureRects: masks, window: AXElementBox(element: window), focus: focus)
    }

    private func listedOnScreenWindows() -> [ListedWindow] {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return [] }
        #endif
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { info in
            guard
                let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                let layer = info[kCGWindowLayer as String] as? Int,
                (0..<20).contains(layer),
                OwnWindows.isPointable(ownerPID: pid, ownPID: ownPID, layer: layer),
                let alpha = info[kCGWindowAlpha as String] as? Double,
                alpha > 0.01,
                let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
                pid != ownPID,
                let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
                let bundleID = app.bundleIdentifier, let appName = app.localizedName
            else { return nil }
            return ListedWindow(pid: pid, bundleID: bundleID, appName: appName, bounds: bounds)
        }
    }

    private func unknownOwnerWindows() -> [CGRect] {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return [] }
        #endif
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { info in
            guard
                let layer = info[kCGWindowLayer as String] as? Int,
                (0..<20).contains(layer),
                let alpha = info[kCGWindowAlpha as String] as? Double,
                alpha > 0.01,
                let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { return nil }
            let pid = info[kCGWindowOwnerPID as String] as? pid_t
            if let pid, pid == ownPID { return nil }
            if let pid, let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
               let bundleID = app.bundleIdentifier, !bundleID.isEmpty,
               let appName = app.localizedName, !appName.isEmpty {
                return nil
            }
            return bounds
        }
    }
}

struct ListedWindow: Sendable, Equatable {
    let pid: pid_t
    let bundleID: String
    let appName: String
    let bounds: CGRect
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
