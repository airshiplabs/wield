import AppKit
import WieldCore

// MARK: - MCP window and registered controls

struct MCPWindow: Sendable {
    let capture: ActCapture
    let bundle: String
    let bounds: CGRect
    let controls: [PointControl]
    let cut: Bool
    let window: AXElementBox
    let needsOCR: Bool
}

extension ElementReader {
    func frontWindow(pid: pid_t) -> AXUIElement? {
        guard focusedAppPID() == pid else { return nil }
        let app = appElement(for: pid)
        #if WIELD_TEST_HOOKS
        if Headless.fixturePID == pid {
            return (copy(app, kAXWindowsAttribute) as? [AXUIElement])?.first
        }
        #endif
        return element(app, kAXFocusedWindowAttribute)
    }

    func current(_ view: MCPWindow) -> Bool {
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
}

extension MCPWindow {
    /// Use IDs from this connection's look, including gaps left by protected fields.
    var marks: [WindowScan.Control] {
        controls.compactMap { control in
            guard !control.isSecure, let frame = capture.controls[control.id]?.description.frame,
                  frame.intersects(bounds) else { return nil }
            let visible = frame.intersection(bounds)
            return WindowScan.Control(point: control, rect: CGRect(
                x: (visible.minX - bounds.minX) / bounds.width, y: (visible.minY - bounds.minY) / bounds.height,
                width: visible.width / bounds.width, height: visible.height / bounds.height))
        }
    }

    func result(ocr: [OCRMerge.Token]?) -> MCPResult {
        let elements: [[String: Any]] = controls.map {
            ["id": $0.id, "kind": $0.kind.rawValue, "label": $0.label ?? "", "isSecure": $0.isSecure,
             "registered": capture.registered($0.id)]
        }
        var data: [String: Any] = ["app": bundle, "window": capture.context.windowTitle ?? "",
            "bounds": [bounds.minX, bounds.minY, bounds.width, bounds.height], "elements": elements, "truncated": cut]
        if let ocr {
            data["ocr"] = ocr.prefix(250).map { token -> [String: Any] in
                let r = token.rect
                return ["text": token.text, "rect": [r.minX, r.minY, r.width, r.height]]
            }
            data["truncated"] = cut || ocr.count > 250
        }
        return MCPResult(MCPProtocol.fenced(data))
    }
}

extension ElementReader {
    /// Only count non-secure content controls. Even an empty document has window buttons.
    func sparseContent(_ targets: [Int: ActTarget]) -> Bool {
        let chrome = [kAXCloseButtonSubrole, kAXMinimizeButtonSubrole, kAXZoomButtonSubrole,
                      kAXFullScreenButtonSubrole, kAXToolbarButtonSubrole]
        var count = 0
        for target in targets.values {
            if target.description.kind == .button,
               let subrole = string(target.element.element, kAXSubroleAttribute), chrome.contains(subrole) { continue }
            count += 1
            if count == 3 { return false }
        }
        return true
    }

    func mcpScan(_ view: MCPWindow) async -> WindowScan? {
        await onQueue {
            guard self.current(view), let scan = self.scanWindow(), scan.pid == view.capture.pid,
                  scan.bounds == view.bounds, scan.bundleID == view.bundle,
                  CFEqual(scan.window.element, view.window.element) else { return nil }
            return scan
        }
    }

    func marksCurrent(_ view: MCPWindow) async -> Bool {
        guard let fresh = await mcpWindow(pid: view.capture.pid, bundle: view.bundle, title: nil,
                                          limit: max(1, view.controls.count)),
              fresh.controls == view.controls, await sameWindow(view, fresh) else { return false }
        return await onQueue {
            view.capture.controls.allSatisfy { id, target in
                guard let live = fresh.capture.controls[id] else { return false }
                return target.description == live.description && CFEqual(target.element.element, live.element.element)
            }
        }
    }
}
