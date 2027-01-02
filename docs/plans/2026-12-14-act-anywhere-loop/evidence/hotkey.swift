import AppKit
import Carbon
// Registers F18 as a Carbon hot key and posts F18 every second; prints whether the hot key fired.
var fired = 0
var handlerRef: EventHandlerRef?
var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in fired += 1; return noErr }, 1, &spec, nil, &handlerRef)
var hotKey: EventHotKeyRef?
let status = RegisterEventHotKey(79, 0, EventHotKeyID(signature: 0x57494C44, id: 1), GetApplicationEventTarget(), 0, &hotKey)
print("register status \(status)"); fflush(stdout)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
var n = 0
Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { t in
    n += 1
    let secure = IsSecureEventInputEnabled()
    let before = fired
    for down in [true, false] {
        let ev = CGEvent(keyboardEventSource: nil, virtualKey: 79, keyDown: down)
        ev?.flags = .maskSecondaryFn
        ev?.post(tap: .cghidEventTap)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { print("post \(n): secureInput=\(secure) hotkey fired +\(fired - before)"); fflush(stdout) }
    if n >= 8 { t.invalidate(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { exit(0) } }
}
app.run()
