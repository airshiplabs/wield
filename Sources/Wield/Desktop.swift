import AppKit

/// Where Wield meets the pointer, the keyboard, and the screen. A headless check run
/// replaces each of these, so it never touches the desktop of the person at the Mac.
@MainActor
enum Desktop {
    // Act never posts or monitors real events in a headless check.
    nonisolated static var allowsLiveInput: Bool {
        #if WIELD_TEST_HOOKS
        !Headless.isOn
        #else
        true
        #endif
    }

    static func post(_ event: CGEvent) {
        guard allowsLiveInput else { return }
        event.post(tap: .cghidEventTap)
    }

    static var pointer: CGPoint {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return Headless.pointer }
        #endif
        return NSEvent.mouseLocation
    }

    static func show(_ window: NSWindow) {
        #if WIELD_TEST_HOOKS
        if Headless.isOn {
            window.level = Headless.level
            window.ignoresMouseEvents = true
        }
        #endif
        window.orderFrontRegardless()
    }

    static func giveKeys(to window: NSWindow) {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return }
        #endif
        window.makeKey()
    }

    static func activateApp() {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return }
        #endif
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension Desktop {
    static func switchApplication(url: URL, bundleID: String, launch: Bool) async -> Bool {
        guard allowsLiveInput, !Task.isCancelled else { return false }
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        if !launch {
            guard apps.count == 1, let app = apps.first, app.bundleURL == url else { return false }
            return app.activate(options: [])
        }
        guard apps.isEmpty else { return false }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        let app = try? await NSWorkspace.shared.openApplication(at: url, configuration: config)
        return app?.bundleIdentifier == bundleID
    }
}
