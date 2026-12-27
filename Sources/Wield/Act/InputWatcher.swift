import AppKit
import Carbon
import WieldCore

/// While a task runs, pause on local and global input. Only inspect the event
/// category and source, never the key or the text.
@MainActor
final class InputWatcher {
    /// Let the owner keep its own controls interactive without accepting input elsewhere.
    var ignores: ((NSEvent) -> Bool)?
    private var monitor: Any?
    private var localMonitor: Any?
    private var secureInputTimer: Timer?
    /// True while another app holds secure keyboard entry, as of the last check.
    private(set) var keysHidden = false

    private static let secureInputCheck: TimeInterval = 0.25

    private static let watched: NSEvent.EventTypeMask = [
        .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged,
        .rightMouseDragged, .otherMouseDragged, .scrollWheel, .keyDown, .flagsChanged,
    ]

    /// Adds each monitor that is not in place yet. The loop calls this on every change while
    /// it watches input, so a monitor already in place is kept, never added twice.
    func start(onInput: @escaping @MainActor (TaskLoop.Pause) -> Void, onKeysHidden: @escaping @MainActor (Bool) -> Void) {
        guard Desktop.allowsLiveInput else { return }
        if monitor == nil {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: Self.watched) { [weak self] event in
                // A global monitor's handler runs on the main thread.
                MainActor.assumeIsolated {
                    guard self?.ignores?(event) != true, let why = Self.pause(for: event) else { return }
                    onInput(why)
                }
            }
        }
        if localMonitor == nil {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.watched) { [weak self] event in
                MainActor.assumeIsolated {
                    if self?.ignores?(event) != true, let why = Self.pause(for: event) { onInput(why) }
                }
                return event
            }
        }
        guard monitor != nil, localMonitor != nil else {
            stop()
            onInput(.keyboard)
            return
        }
        if secureInputTimer == nil {
            let timer = Timer(timeInterval: Self.secureInputCheck, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkSecureInput(onKeysHidden) }
            }
            RunLoop.main.add(timer, forMode: .common)
            // Set before the first check: a change it reports can call `start` again, which
            // then finds this timer, where it would otherwise add a second one that `stop` never ends.
            secureInputTimer = timer
            checkSecureInput(onKeysHidden)
        }
    }

    func stop() {
        for watching in [monitor, localMonitor].compactMap({ $0 }) { NSEvent.removeMonitor(watching) }
        monitor = nil
        localMonitor = nil
        secureInputTimer?.invalidate()
        secureInputTimer = nil
        keysHidden = false
    }

    private func checkSecureInput(_ onKeysHidden: @MainActor (Bool) -> Void) {
        let hidden = IsSecureEventInputEnabled()
        guard hidden != keysHidden else { return }
        keysHidden = hidden
        onKeysHidden(hidden)
    }

    private static func pause(for event: NSEvent) -> TaskLoop.Pause? {
        let cg = event.cgEvent
        guard HardwareClickGate.shouldPause(
            processID: cg?.getIntegerValueField(.eventSourceUnixProcessID),
            ownPID: Int64(ProcessInfo.processInfo.processIdentifier),
            marked: cg?.getIntegerValueField(.eventSourceUserData) == InputPoster.marker
        ) else { return nil }
        return event.type == .keyDown || event.type == .flagsChanged ? .keyboard : .pointer
    }
}
