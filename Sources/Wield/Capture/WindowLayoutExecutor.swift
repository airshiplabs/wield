import AppKit
import WieldCore

/// Queue-confined history for one focused window. Changing windows discards its undo stack.
final class WindowLayoutExecutor: @unchecked Sendable {
    private let reader: ElementReader
    private var lastWindow: AXUIElement?
    private var history = WindowGeometry()

    #if WIELD_TEST_HOOKS
    private(set) var frameCheck = "No write attempted"
    #endif

    init(reader: ElementReader) { self.reader = reader }

    @MainActor
    func apply(_ layout: RuleRouter.Layout, pid: pid_t, approval: VoiceAuthorization? = nil, scan: WindowScan? = nil) async -> Bool {
        guard let height = NSScreen.screens.first?.frame.height else { return false }
        let screens = NSScreen.screens.map { ScreenGeometry.flipped($0.visibleFrame, primaryScreenHeight: height) }
        return await reader.onQueue { [self] in
            guard let (window, _, current) = reader.activeWindow(pid: pid) else { return false }
            if window != lastWindow {
                lastWindow = window
                history = WindowGeometry()
            }
            func area(_ rect: CGRect) -> CGFloat {
                let overlap = rect.intersection(current)
                return overlap.isNull ? 0 : overlap.width * overlap.height
            }
            guard let visible = screens.max(by: { area($0) < area($1) }), area(visible) > 0 else { return false }
            var next = history
            let target: CGRect?
            if layout == .restore {
                target = next.restore(on: screens)
                if target == nil { history = next }
            } else {
                target = WindowGeometry.target(layout, visibleFrame: visible, currentFrame: current)
                if target != current { next.record(current) }
            }
            guard let target, screens.contains(where: target.intersects),
                  reader.activeWindow(pid: pid)?.0 == window else { return false }
            if approval != nil {
                guard let scan, reader.matchesOnQueue(scan) else { return false }
            }
            let permitted = { approval?.permits(.windowLayout(layout), pid: pid) ?? true }
            guard permitted() else { return false }
            let wrote = write(target, to: window, permitted: permitted)
            let observed = reader.frame(of: window)
            #if WIELD_TEST_HOOKS
            frameCheck = "target \(target), observed \(String(describing: observed)), wrote \(wrote)"
            #endif
            guard wrote, let observed, WindowGeometry.matches(observed, target: target) else {
                if permitted(), reader.activeWindow(pid: pid)?.0 == window { _ = write(current, to: window, permitted: permitted) }
                return false
            }
            history = next
            return true
        }
    }

    @MainActor
    func restore(pid: pid_t) async -> Bool { await apply(.restore, pid: pid) }

    private func write(_ frame: CGRect, to window: AXUIElement, permitted: () -> Bool) -> Bool {
        var point = frame.origin, size = frame.size
        guard let position = AXValueCreate(.cgPoint, &point), let extent = AXValueCreate(.cgSize, &size) else { return false }
        // AppKit can constrain either operation against the previous frame.
        return permitted() && AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, extent) == .success &&
            permitted() && AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position) == .success &&
            permitted() && AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, extent) == .success
    }
}
