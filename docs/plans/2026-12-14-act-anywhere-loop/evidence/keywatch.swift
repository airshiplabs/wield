import AppKit
import Carbon
// Counts keyDown events a global monitor sees, while posting F18 (key code 79) every second.
final class D: NSObject, NSApplicationDelegate {
    var seen = 0
    var monitor: Any?
    func applicationDidFinishLaunching(_ n: Notification) {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { e in
            self.seen += 1
            print("  monitor saw keyDown code=\(e.keyCode)"); fflush(stdout)
        }
        print("monitor installed: \(monitor != nil), trusted: \(AXIsProcessTrusted())"); fflush(stdout)
        var n = 0
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { t in
            n += 1
            let secure = IsSecureEventInputEnabled()
            let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
            let before = self.seen
            for down in [true, false] {
                let ev = CGEvent(keyboardEventSource: nil, virtualKey: 79, keyDown: down)
                ev?.flags = .maskSecondaryFn
                ev?.post(tap: .cghidEventTap)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                print("post \(n): secureInput=\(secure) front=\(front) seen +\(self.seen - before)"); fflush(stdout)
            }
            if n >= 8 { t.invalidate(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { exit(0) } }
        }
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let d = D(); app.delegate = d; app.run()
