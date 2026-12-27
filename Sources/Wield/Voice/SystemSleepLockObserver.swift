import AppKit

/// Process-lifetime observers. Lock and sleep never queue a restart on unlock.
@MainActor
final class SystemSleepLockObserver {
    static let shared = SystemSleepLockObserver()
    var onInterrupt: (() -> Void)?

    private init() {
        let halt: @Sendable (Notification) -> Void = { _ in
            MainActor.assumeIsolated { SystemSleepLockObserver.shared.interrupt() }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main, using: halt)
        }
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: halt
        )
    }

    func interrupt() {
        VoiceSpeaker.shared.stop()
        SpeechListener.interruptActive()
        onInterrupt?()
    }
}
