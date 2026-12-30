import AppKit
import WieldCore

/// Only this button's physical down event can approve. A posted action,
/// an AX press or a Return key in another app has no approval callback.
@MainActor private final class ApprovalButton: NSButton {
    var confirm: (() -> Void)?
    override func mouseDown(with event: NSEvent) {
        guard event.window === window, bounds.contains(convert(event.locationInWindow, from: nil)),
              HardwareClickGate.acceptsApproval(event) else { return }
        confirm?()
    }
}

@MainActor final class MCPApproval {
    private var pending: CheckedContinuation<Bool, Never>?
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 460, height: 230),
                                styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)

    func ask(agent: String, app: String, action: String, session: Bool) async -> Bool {
        guard Desktop.allowsLiveInput, !Task.isCancelled else { return false }
        panel.title = "Wield • \(agent)"
        panel.level = .floating
        let scope = session ? "Allow ordinary steps in this window for up to 10 steps or 5 minutes?" : "Allow this step once?"
        let label = NSTextField(wrappingLabelWithString: "\(scope)\n\(app)\n\n\(action)")
        label.frame = NSRect(x: 20, y: 65, width: 420, height: 145)
        let deny = NSButton(title: "Deny", target: self, action: #selector(decline))
        deny.frame = NSRect(x: 200, y: 15, width: 110, height: 36)
        let allow = ApprovalButton(frame: NSRect(x: 310, y: 15, width: 130, height: 36))
        allow.title = session ? "Allow session" : "Allow once"
        allow.bezelStyle = .rounded
        allow.confirm = { [weak self] in self?.finish(true) }
        panel.contentView?.subviews = [label, deny, allow]
        panel.center()
        let timeout = Task {
            try? await Task.sleep(for: .seconds(30))
            self.finish(false)
        }
        defer { timeout.cancel(); panel.orderOut(nil) }
        return await withTaskCancellationHandler {
            await withCheckedContinuation {
                pending = $0
                if Task.isCancelled { finish(false) }
                else { Desktop.show(panel) }
            }
        } onCancel: {
            Task { @MainActor in self.finish(false) }
        }
    }

    @objc private func decline() { finish(false) }
    private func finish(_ answer: Bool) {
        pending?.resume(returning: answer)
        pending = nil
    }
}
