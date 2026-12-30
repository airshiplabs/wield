import AppKit
import WieldCore

struct ActivityCapture {
    let kind: ActivityActionKind
    let target: Task<ActivityTarget?, Never>?

    init(_ kind: ActivityActionKind, _ target: Task<ActivityTarget?, Never>? = nil) {
        self.kind = kind
        self.target = target
    }

    @MainActor func finish(_ result: ActivityOutcome, in activity: ActivityController, token: UInt64?) {
        guard let token else { return }
        Task {
            let now = activity.clock()
            let row = ActivityRecord(kind, target: await target?.value, verdict: .notApplicable,
                                     outcome: result, timestamp: now, now: now)
            activity.record(row, token: token)
        }
    }
}

extension ElementReader {
    func activityTarget(for target: HoverTarget) async -> ActivityTarget? {
        await onQueue {
            let element = target.element.element
            guard let app = self.allowedApp(for: element, pid: target.pid), self.canReadText(element) else { return nil }
            return ActivityTarget(bundleID: app.bundleIdentifier, name: app.localizedName)
        }
    }

    func activityTarget(forRegion frame: CGRect) async -> ActivityTarget? {
        await onQueue {
            var options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
            #if WIELD_TEST_HOOKS
            if Headless.fixturePID != nil { options = .optionOnScreenOnly }
            #endif
            guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return nil }
            var windows = [ActivityTargetGate.Window]()
            for info in list {
                let pid = info[kCGWindowOwnerPID as String] as? pid_t
                let layer = info[kCGWindowLayer as String] as? Int
                #if WIELD_TEST_HOOKS
                let fixture = Headless.fixturePID
                #else
                let fixture: pid_t? = nil
                #endif
                if let fixture, pid != fixture { continue }
                if fixture == nil, let layer, !(0..<20).contains(layer) { continue }
                if let pid, let layer, !OwnWindows.isPointable(ownerPID: pid, ownPID: getpid(), layer: layer) { continue }
                let alpha = info[kCGWindowAlpha as String] as? Double
                if let alpha, alpha <= 0.01 { continue }
                guard let dict = info[kCGWindowBounds as String] as? NSDictionary,
                      let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary) else { return nil }
                guard frame.intersects(bounds) else { continue }
                guard let pid, layer != nil, let alpha, alpha > 0.01 else { return nil }
                guard pid != getpid(), let app = NSRunningApplication(processIdentifier: pid),
                      !app.isTerminated else { return nil }
                let target = ActivityTarget(bundleID: app.bundleIdentifier, name: app.localizedName)
                windows.append(.init(frame: bounds, target: target, owner: info[kCGWindowOwnerName as String] as? String))
            }
            return ActivityTargetGate.resolveRegion(topLeftFrame: frame, windows: windows)
        }
    }
}
