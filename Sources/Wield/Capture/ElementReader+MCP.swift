import AppKit
import ApplicationServices
import os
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
    var identity: MCPPolicy.Window {
        MCPPolicy.Window(pid: capture.pid, id: UInt64(CFHash(window.element)), bounds: bounds)
    }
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
        if let suppliedStillFront { return suppliedStillFront(view) }
        return await onQueue { self.current(view) }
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

extension ElementReader {
    func mcpWindow(pid: pid_t, bundle: String, title: String?, limit: Int) async -> MCPWindow? {
        if let suppliedMCPWindow { return suppliedMCPWindow(pid, bundle) }
        return await onQueue {
            guard let window = self.frontWindow(pid: pid),
                  let app = self.allowedApp(for: window, pid: pid), app.bundleIdentifier == bundle,
                  let name = app.localizedName, self.canReadText(window),
                  let bounds = self.frame(of: window), Screenshotter.validWindowBounds(bounds) else { return nil }
            let actual = self.string(window, kAXTitleAttribute)
            guard title == nil || title == actual else { return nil }
            let scan = self.scanControls(from: window, app: app, limit: limit)
            let context = PointContext(appName: name, windowTitle: actual,
                actions: .element(text: .readOnly, controls: scan.controls, listCut: scan.cut))
            let capture = ActCapture(context: context, pid: pid, app: app, edit: nil, controls: scan.targets, isMCP: true)
            let view = MCPWindow(capture: capture, bundle: bundle, bounds: bounds,
                                 controls: scan.controls, cut: scan.cut, window: AXElementBox(element: window),
                                 needsOCR: !scan.cut && self.sparseContent(scan.targets))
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
        if case let .click(point) = step {
            return await matchesPoint(point, target: target, view: view)
        }
        return await onQueue {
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
