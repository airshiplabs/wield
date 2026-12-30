import AppKit
import WieldCore

extension ElementReader {
    #if WIELD_TEST_HOOKS
    private func tracePoint(_ stage: String) {
        guard !Headless.isOn else { return }
        FileHandle.standardError.write(Data(("point_stage=" + stage + "\n").utf8))
    }
    #endif

    /// A global click can land on a floating window even when the app still has focus.
    private func exposed(_ point: CGPoint, in view: MCPWindow) -> Bool {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return Headless.fixturePID == view.capture.pid }
        tracePoint("window_list")
        #endif
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for info in windows {
            guard let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: dict), frame.contains(point),
                  info[kCGWindowAlpha as String] as? Double != 0 else { continue }
            #if WIELD_TEST_HOOKS
            let pid = info[kCGWindowOwnerPID as String] as? pid_t
            let layer = info[kCGWindowLayer as String] as? Int ?? -1
            let owner = info[kCGWindowOwnerName as String] as? String
            let alpha = info[kCGWindowAlpha as String] as? Double ?? -1
            let bounds = view.bounds
            if pid == view.capture.pid {
                tracePoint("dx=\(frame.minX - bounds.minX) dy=\(frame.minY - bounds.minY) " +
                           "dw=\(frame.width - bounds.width) dh=\(frame.height - bounds.height)")
            }
            tracePoint("layer=\(layer) alpha=\(alpha) samePID=\(pid == view.capture.pid) sameFrame=\(frame == view.bounds) " +
                       "server=\(owner == "Window Server") dock=\(owner == "Dock") own=\(pid == getpid()) " +
                       "origin=\(frame.origin == view.bounds.origin) size=\(frame.size == view.bounds.size)")
            #endif
            return info[kCGWindowOwnerPID as String] as? pid_t == view.capture.pid
                && info[kCGWindowLayer as String] as? Int == 0 && frame == view.bounds
        }
        return false
    }

    func mcpPoint(_ point: CGPoint, view: MCPWindow) async -> ActTarget? {
        await onQueue { self.pointTarget(point, view: view) }
    }

    func pointTarget(_ point: CGPoint, view: MCPWindow) -> ActTarget? {
        let pid = view.capture.pid
        #if WIELD_TEST_HOOKS
        tracePoint("scan")
        #endif
        guard view.bounds.contains(point), current(view), let scan = scanWindow(),
              CFEqual(scan.window.element, view.window.element), scan.bounds == view.bounds,
              scan.pid == pid, scan.bundleID == view.bundle, exposed(point, in: view) else { return nil }
        let app = view.capture.app
        if scan.secureRects.contains(where: { $0.contains(point) }) {
            return protectedTarget(view.window.element, kind: nil, app: app)
        }
        var hit: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(appElement(for: pid), Float(point.x), Float(point.y), &hit)
        #if WIELD_TEST_HOOKS
        tracePoint("hit=\(status.rawValue)")
        #endif
        guard status == .success || status == .noValue else { return nil }
        guard let hit else {
            // No hit is distinct from a failed AX read. Require one click and the same empty hit on recheck.
            return ActTarget(description: .unread(appPID: pid, appName: scan.appName), element: view.window)
        }
        guard (element(hit, kAXWindowAttribute) ?? hit) == view.window.element else { return nil }
        #if WIELD_TEST_HOOKS
        tracePoint("ancestry")
        #endif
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
