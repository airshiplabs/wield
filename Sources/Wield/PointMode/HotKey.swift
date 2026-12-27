import AppKit
import Carbon.HIToolbox
import WieldCore

struct KeyCombo: Codable, Equatable, Sendable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var display: String

    static let standard = KeyCombo(
        keyCode: UInt32(kVK_Space),
        carbonModifiers: UInt32(controlKey | optionKey),
        display: "⌃⌥Space"
    )

    static let standardAsk = KeyCombo(
        keyCode: UInt32(kVK_Space),
        carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
        display: "⌃⌥⇧Space"
    )

    static let escape = KeyCombo(keyCode: UInt32(kVK_Escape), carbonModifiers: 0, display: "Esc")

    init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.control, .option, .shift, .command])
        guard !flags.intersection([.control, .option, .command]).isEmpty else { return nil }
        var modifiers = 0
        var symbols = ""
        if flags.contains(.control) { modifiers |= controlKey; symbols += "⌃" }
        if flags.contains(.option) { modifiers |= optionKey; symbols += "⌥" }
        if flags.contains(.shift) { modifiers |= shiftKey; symbols += "⇧" }
        if flags.contains(.command) { modifiers |= cmdKey; symbols += "⌘" }
        let key: String = switch Int(event.keyCode) {
        case kVK_Space: "Space"
        case kVK_Return: "Return"
        case kVK_Tab: "Tab"
        default: event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)"
        }
        self.init(keyCode: UInt32(event.keyCode), carbonModifiers: UInt32(modifiers), display: symbols + key)
    }
}

struct HotKeyError: LocalizedError {
    let combo: KeyCombo
    let status: OSStatus

    var errorDescription: String? {
        "macOS refused the shortcut \(combo.display) (error \(status)). Another app may own it. Pick a different one in Settings."
    }
}

@MainActor
final class HotKeyCenter {
    struct Token: Hashable {
        fileprivate let id: UInt32
    }

    static let shared = HotKeyCenter()

    nonisolated private static let signature: OSType = 0x5448_5741
    private struct Binding {
        let combo: KeyCombo
        let press: () -> Void
        let release: (() -> Void)?
        let lost: (() -> Void)?
    }

    private var bindings: [UInt32: Binding] = [:]
    private var held: [UInt32: Task<Void, Never>] = [:]
    private var references: [UInt32: EventHotKeyRef] = [:]
    var heldChords: Set<KeyChord> {
        Set(bindings.values.compactMap { binding in
            let combo = binding.combo
            guard let code = UInt16(exactly: combo.keyCode) else { return nil }
            var modifiers = Set<ActionKey.Modifier>()
            if combo.carbonModifiers & UInt32(controlKey) != 0 { modifiers.insert(.control) }
            if combo.carbonModifiers & UInt32(optionKey) != 0 { modifiers.insert(.option) }
            if combo.carbonModifiers & UInt32(shiftKey) != 0 { modifiers.insert(.shift) }
            if combo.carbonModifiers & UInt32(cmdKey) != 0 { modifiers.insert(.command) }
            return KeyChord(keyCode: code, modifiers: modifiers)
        })
    }

    private var nextID: UInt32 = 1
    private var handlerInstalled = false

    func register(_ combo: KeyCombo, action: @escaping () -> Void) throws -> Token {
        try register(combo, onPress: action, onRelease: nil)
    }

    func register(_ combo: KeyCombo, onPress: @escaping () -> Void, onRelease: (() -> Void)?,
                  onLostRelease: (() -> Void)? = nil) throws -> Token {
        let binding = Binding(combo: combo, press: onPress, release: onRelease, lost: onLostRelease)
        let id = nextID
        nextID += 1
        #if WIELD_TEST_HOOKS
        if Headless.isOn {
            bindings[id] = binding
            return Token(id: id)
        }
        #endif
        let installation = installHandlerIfNeeded()
        guard installation == noErr else { throw HotKeyError(combo: combo, status: installation) }
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.carbonModifiers,
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else {
            throw HotKeyError(combo: combo, status: status)
        }
        references[id] = reference
        bindings[id] = binding
        return Token(id: id)
    }

    func unregister(_ token: Token) {
        if let reference = references.removeValue(forKey: token.id) {
            UnregisterEventHotKey(reference)
        }
        release(token.id, lost: true)
        bindings[token.id] = nil
    }

    private func release(_ id: UInt32, lost: Bool) {
        guard let task = held.removeValue(forKey: id), let binding = bindings[id] else { return }
        task.cancel()
        if lost, let cancel = binding.lost { cancel() } else { binding.release?() }
    }

    private func fire(_ id: UInt32, down: Bool) {
        guard let binding = bindings[id] else { return }
        guard down else { release(id, lost: false); return }
        guard held[id] == nil else { return }
        if binding.release != nil {
            held[id] = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
                    guard let self else { return }
                    if !self.isDown(binding.combo) {
                        self.release(id, lost: true)
                        return
                    }
                }
            }
        }
        if binding.combo == .escape { VoiceSpeaker.shared.stop() }
        binding.press()
    }

    #if WIELD_TEST_HOOKS
    var simulatedKeys: Set<UInt32> = []
    #endif

    private func isDown(_ combo: KeyCombo) -> Bool {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return simulatedKeys.contains(combo.keyCode) }
        #endif
        guard let key = CGKeyCode(exactly: combo.keyCode) else { return false }
        return CGEventSource.keyState(.combinedSessionState, key: key)
    }

    private func installHandlerIfNeeded() -> OSStatus {
        guard !handlerInstalled else { return noErr }
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr else { return status }
                let id = hotKeyID.id
                guard hotKeyID.signature == HotKeyCenter.signature else { return OSStatus(eventNotHandledErr) }
                let down = GetEventKind(event) == UInt32(kEventHotKeyPressed)
                MainActor.assumeIsolated { HotKeyCenter.shared.fire(id, down: down) }
                return noErr
            },
            types.count,
            &types,
            nil,
            nil
        )
        handlerInstalled = status == noErr
        return status
    }
}

#if WIELD_TEST_HOOKS
extension HotKeyCenter {
    var globalShortcutCount: Int { references.count }

    /// Runs the shortcut that `event` presses, if one is registered.
    func press(_ event: NSEvent) -> Bool {
        let modifiers: [(NSEvent.ModifierFlags, Int)] = [
            (.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey),
        ]
        let pressed = modifiers.filter { event.modifierFlags.contains($0.0) }.reduce(0) { $0 | $1.1 }
        let code = UInt32(event.keyCode)
        if event.type == .keyUp, let id = held.keys.first(where: { bindings[$0]?.combo.keyCode == code }) {
            simulatedKeys.remove(code)
            fire(id, down: false)
            return true
        }
        let match = bindings.first {
            $0.value.combo.keyCode == code && $0.value.combo.carbonModifiers == UInt32(pressed)
        }
        guard let match else { return false }
        if event.type == .keyDown { simulatedKeys.insert(code) } else { simulatedKeys.remove(code) }
        fire(match.key, down: event.type == .keyDown)
        return true
    }
}
#endif
