import AppKit
import WieldCore

extension ElementReader {
    /// A click-through overlay can precede the actual hit window in the window list.
    @MainActor private func exposed(_ point: CGPoint, in view: MCPWindow) -> Bool {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return Headless.fixturePID == view.capture.pid }
        #endif
        guard let height = NSScreen.screens.first?.frame.height else { return false }
        let location = ScreenGeometry.flipped(point, primaryScreenHeight: height)
        let hit = NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: 0)
        guard hit > 0, let id = CGWindowID(exactly: hit),
              let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]],
              windows.count == 1, let info = windows.first,
              info[kCGWindowNumber as String] as? CGWindowID == id,
              info[kCGWindowOwnerPID as String] as? pid_t == view.capture.pid,
              info[kCGWindowLayer as String] as? Int == 0,
              info[kCGWindowIsOnscreen as String] as? Bool == true,
              let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0,
              let dict = info[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: dict) else { return false }
        return frame == view.bounds && frame.contains(point)
    }

    func mcpPoint(_ point: CGPoint, view: MCPWindow) async -> ActTarget? {
        guard view.bounds.contains(point), await exposed(point, in: view) else { return nil }
        return await onQueue { self.pointTarget(point, view: view) }
    }

    func matchesPoint(_ point: CGPoint, target: ActTarget, view: MCPWindow) async -> Bool {
        guard let fresh = await mcpPoint(point, view: view), !fresh.description.isSecure,
              fresh.description == target.description,
              await onQueue({ CFEqual(fresh.element.element, target.element.element) && self.current(view) })
        else { return false }
        // A panel may have appeared during the Accessibility reads.
        return await exposed(point, in: view)
    }

    private func pointTarget(_ point: CGPoint, view: MCPWindow) -> ActTarget? {
        let pid = view.capture.pid
        guard current(view), let scan = scanWindow(),
              CFEqual(scan.window.element, view.window.element), scan.bounds == view.bounds,
              scan.pid == pid, scan.bundleID == view.bundle else { return nil }
        let app = view.capture.app
        if scan.secureRects.contains(where: { $0.contains(point) }) {
            return protectedTarget(view.window.element, kind: nil, app: app)
        }
        var hit: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(appElement(for: pid), Float(point.x), Float(point.y), &hit)
        guard status == .success || status == .noValue else { return nil }
        guard let hit else {
            // No hit is distinct from a failed AX read. Require one click and the same empty hit on recheck.
            return ActTarget(description: .unread(appPID: pid, appName: scan.appName), element: view.window)
        }
        guard (element(hit, kAXWindowAttribute) ?? hit) == view.window.element else { return nil }
        var node = hit
        var candidate: (AXUIElement, PointControl.Kind)?
        for _ in 0..<100 {
            guard allowedApp(for: node, pid: pid) == app else { return nil }
            guard canReadText(node), let role = string(node, kAXRoleAttribute) else {
                return protectedTarget(node, kind: nil, app: app)
            }
            if CFEqual(node, view.window.element) {
                if let (control, kind) = candidate {
                    return describeAction(control, kind: kind, app: app)
                }
                return describeAction(hit, kind: nil, app: app)
            }
            if candidate == nil, let kind = Self.kind(ofRole: role) { candidate = (node, kind) }
            guard let parent = element(node, kAXParentAttribute) else { return nil }
            node = parent
        }
        return nil
    }

    func recheck(_ target: ActTarget, step: ActionStep, view: MCPWindow, label: String?) async -> Bool {
        if let label {
            guard let fresh = await mcpWindow(pid: view.capture.pid, bundle: view.bundle, title: nil, limit: 250),
                  !fresh.cut, await sameWindow(view, fresh) else { return false }
            let matches = fresh.controls.filter { $0.label == label }
            guard matches.count == 1, let live = fresh.capture.controls[matches[0].id],
                  await onQueue({ CFEqual(live.element.element, target.element.element) }) else { return false }
        }
        return await mcpMatches(target, step: step, view: view)
    }
}
