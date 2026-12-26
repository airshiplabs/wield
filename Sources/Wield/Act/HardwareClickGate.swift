import AppKit
import WieldCore

/// Evaluate synchronously on the down event for the approval control. A key
/// repeat, mouse-up, timer, or accessibility invocation has no such evidence.
private struct ApprovalSource: EventSourceProviding {
    let processID: Int64?
    let isHardwareSource: Bool
    let isDownInSession: Bool
    let isDownOnDevice: Bool

    init?(_ event: NSEvent) {
        guard let cg = event.cgEvent, let source = CGEventSource(event: cg),
              cg.timestamp > 0, cg.getIntegerValueField(.eventSourceUserData) == 0 else { return nil }
        processID = cg.getIntegerValueField(.eventSourceUnixProcessID)
        isHardwareSource = source.sourceStateID == .hidSystemState
            && cg.getIntegerValueField(.eventSourceStateID) == Int64(CGEventSourceStateID.hidSystemState.rawValue)
        switch (event.type, cg.type) {
        case (.leftMouseDown, .leftMouseDown):
            isDownInSession = CGEventSource.buttonState(.combinedSessionState, button: .left)
            isDownOnDevice = CGEventSource.buttonState(.hidSystemState, button: .left)
        case (.keyDown, .keyDown) where !event.isARepeat:
            isDownInSession = CGEventSource.keyState(.combinedSessionState, key: event.keyCode)
            isDownOnDevice = CGEventSource.keyState(.hidSystemState, key: event.keyCode)
        default:
            return nil
        }
    }
}

extension HardwareClickGate {
    @MainActor static func acceptsApproval(_ event: NSEvent) -> Bool {
        Desktop.allowsLiveInput && accepts(ApprovalSource(event))
    }
}
