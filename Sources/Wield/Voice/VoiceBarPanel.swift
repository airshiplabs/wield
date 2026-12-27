import AppKit
import SwiftUI
import WieldCore

final class VoiceBarPanel: NSPanel {
    var reviewing = false
    var onResign: (() -> Void)?
    override func resignKey() {
        super.resignKey()
        onResign?()
    }
    override var canBecomeKey: Bool { reviewing }
    override var canBecomeMain: Bool { false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }
}

/// Owns presentation and consent only. The coordinator must revalidate the target before dispatch.
@MainActor @Observable
final class VoiceBar {
    enum Microphone: String { case off = "Mic off", listening = "Listening", wake = "Wake word on" }

    struct Preview {
        enum Effect: String { case replacement, click, scroll, typing, undo, menu, layout, shortcut, launch, focus }
        let app: String
        let change: String
        let effect: Effect
        let expires: ContinuousClock.Instant
    }

    private(set) var session = VoiceSessionState(id: UUID())
    private(set) var mic: Microphone = .off
    private(set) var transcript = ""
    var echoWarning = false
    private(set) var level: Float = 0
    private(set) var preview: Preview?
    private(set) var reviewing = false {
        didSet {
            if reviewing != oldValue && preview == nil { layout() }
        }
    }
    private(set) var step = ""
    private(set) var instruction = ""
    private(set) var panel: VoiceBarPanel?
    private(set) var undoPreview: (() -> Preview?)?
    let marks = VoiceAnnotations()
    var onUndo: (() -> Void)?
    var onChange: (() -> Void)?
    var onStop: (() -> Void)?
    var onApproved: ((VoiceSessionState.ApprovalID) -> Void)?
    var onMode: ((VoiceControlMode) -> Void)?
    var announce: (String) -> Void = { line in
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: line, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }

    private let status = NSMenuItem()
    private let reviewItem = NSMenuItem(title: "Review voice controls", action: #selector(review), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(pause), keyEquivalent: "")
    private let stopItem = NSMenuItem(title: "Stop", action: #selector(stop), keyEquivalent: "")
    private weak var statusButton: NSStatusBarButton?
    private var escape: HotKeyCenter.Token?
    private var expiry: Task<Void, Never>?
    private var nextSample = ContinuousClock.now
    private var lastAnnouncement = ""
    private var target: CGRect?
    private var screen: NSScreen?

    func install(in menu: NSMenu, button: NSStatusBarButton?) {
        statusButton = button
        for item in [status, reviewItem, pauseItem, stopItem] {
            item.target = self
            menu.addItem(item)
        }
        updateMenu()
    }

    var canPause: Bool {
        panel != nil && ![.idle, .error, .paused].contains(session.phase)
    }

    private func updateMenu() {
        onChange?()
        status.title = "\(session.mode == .guide ? "Guide" : "Act") · \(mic.rawValue)"
        for item in [status, reviewItem, pauseItem, stopItem] { item.isHidden = panel == nil }
        pauseItem.isHidden = !canPause
        let symbol = mic == .off ? "cursorarrow.rays" : "mic.fill"
        statusButton?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Wield · \(mic.rawValue)")
    }

    /// Target is in global AppKit points (bottom-left origin). Guide captures use top-left points.
    @discardableResult
    func start(mode: VoiceControlMode = .guide, target: CGRect? = nil) -> Bool {
        stop()
        guard let display = NSScreen.screens.first(where: { $0.frame.contains(target?.origin ?? Desktop.pointer) })
                ?? NSScreen.main else { return false }
        do { escape = try HotKeyCenter.shared.register(.escape) { [weak self] in self?.stop() } }
        catch { return false }
        let panel = VoiceBarPanel()
        self.panel = panel
        panel.onResign = { [weak self, weak panel] in
            panel?.reviewing = false
            self?.reviewing = false
        }
        marks.onDrift = { [weak self] in self?.stop() }
        self.target = target
        screen = display
        session = VoiceSessionState(id: UUID(), mode: mode)
        session.handle(.start)
        panel.contentView = NSHostingView(rootView: VoiceBarView(bar: self))
        layout()
        Desktop.show(panel)
        changed()
        return true
    }

    private func layout() {
        guard let panel, let visible = screen?.visibleFrame else { return }
        let width = min(400, visible.width - 24)
        let reviewHeight: CGFloat = (preview?.change.count ?? 0) > 100 ? 304 : 248
        let contentHeight: CGFloat = preview != nil ? reviewHeight : (reviewing ? 304 : 142)
        let height = min(visible.height * 0.6, contentHeight + (width < 360 ? 60 : 0))
        var frame = CGRect(x: visible.midX - width / 2, y: visible.minY + 16, width: width, height: height)
        if let target, target.intersects(frame) {
            frame.origin.y = min(target.maxY + 12, visible.maxY - height - 12)
        }
        panel.setFrame(frame.integral, display: true)
    }

    func microphone(_ state: Microphone) {
        guard panel?.isVisible == true, session.phase == .listening || state == .off else { return }
        echoWarning = false
        mic = state
        level = 0
        nextSample = .now
        updateMenu()
        if state != .off { speakStatus(state.rawValue) }
    }

    func fail(_ reason: String) {
        guard panel != nil else { return }
        session.handle(.fail)
        interrupt()
        transcript = ""
        step = ""
        instruction = reason
        layout()
        changed()
        speakStatus(reason)
    }

    func complete() {
        session.handle(.finish)
        changed()
    }

    func beginUndo() {
        guard session.phase == .idle, undoPreview != nil, session.mode == .act else { return }
        session = VoiceSessionState(id: UUID(), mode: .act)
        session.handle(.start)
        route("Restore window")
    }

    func speaking() {
        session.handle(.speak)
        changed()
    }

    func partial(_ text: String, rms: Float, now: ContinuousClock.Instant = .now) {
        guard session.phase == .listening, mic == .listening else { return }
        // Live text follows the latest words, even after the spoken reply limit.
        let tail = String(text.unicodeScalars.suffix(960))
        transcript = String(VoiceSpeaker.spokenText(tail, limit: 960).suffix(240))
        if now >= nextSample {
            level = rms.isFinite ? min(1, max(0, rms)) : 0
            nextSample = now + .milliseconds(100)
        }
    }

    func route(_ text: String) {
        guard panel != nil else { return }
        let previous = session.phase
        session.handle(.utterance(text))
        guard session.phase != previous else { return }
        if session.phase == .idle { stop(); return }
        if session.phase == .paused { showPause(); return }
        if previous == .paused && session.phase == .listening {
            transcript = ""
            step = ""
            instruction = ""
            lastAnnouncement = ""
            changed()
            return
        }
        guard previous == .listening, session.phase == .routing else { return }
        microphone(.off)
        transcript = VoiceSpeaker.spokenText(text)
        session.handle(.routed)
        changed()
    }

    func progress(_ text: String, index: Int, total: Int? = nil) {
        guard [.guiding, .planning, .acting].contains(session.phase) else { return }
        marks.clear()
        step = "Step \(index)" + (total.map { " of \($0)" } ?? "")
        instruction = VoiceSpeaker.spokenText(text, limit: 16_384)
        speakStatus("\(step). \(VoiceSpeaker.spokenText(instruction))")
    }

    /// No visual data is accepted until the coordinator validates the capture and its safe bounds.
    func guide(_ reply: GuideReply, index: Int, capture: CGRect, isCurrentAndSafe: @escaping @MainActor () -> Bool) {
        guard session.phase == .guiding, let panel, isCurrentAndSafe() else { marks.clear(); return }
        progress(reply.text, index: index)
        if let plan = reply.plan {
            marks.show(plan, capture: capture, bar: panel, preview: false, isCurrentAndSafe: isCurrentAndSafe)
        }
    }

    func switchMode(_ mode: VoiceControlMode) {
        guard mode != session.mode, session.phase != .acting else { return }
        stop()
        session = VoiceSessionState(id: UUID(), mode: mode)
        onMode?(mode)
    }

    func requestApproval(_ value: Preview) {
        guard value.expires > .now, [.planning, .acting].contains(session.phase) else { return }
        marks.clear()
        undoPreview = nil
        session.handle(.requestApproval)
        expiry?.cancel()
        preview = value
        layout()
        changed()
        expiry = Task { [weak self, id = session.pendingApproval] in
            do { try await Task.sleep(until: value.expires, clock: .continuous) } catch { return }
            if self?.session.pendingApproval == id { self?.pause() }
        }
    }

    func approve(_ id: VoiceSessionState.ApprovalID, event: NSEvent, shown: TimeInterval) {
        guard event.type == .leftMouseDown, event.timestamp > shown,
              event.window === panel, panel?.isVisible == true,
              HardwareClickGate.acceptsApproval(event) else { return }
        consume(id)
    }

    private func consume(_ id: VoiceSessionState.ApprovalID) {
        guard session.pendingApproval == id, let preview, preview.expires > .now else { return }
        session.handle(.hardwareApproved(id))
        self.preview = nil
        expiry?.cancel()
        layout()
        changed()
        onApproved?(id)
    }

    #if WIELD_TEST_HOOKS
    func verifyConsumption(_ id: VoiceSessionState.ApprovalID) { consume(id) }
    #endif

    /// The provider checks the unchanged document and returns a new inverse preview, never a keypress.
    func offerUndo(_ verifiedInverse: @escaping () -> Preview?) {
        guard session.phase == .acting, let inverse = verifiedInverse(),
              inverse.effect == .undo, inverse.expires > .now else { undoPreview = nil; return }
        undoPreview = verifiedInverse
    }

    func reviewUndo() {
        if let onUndo { onUndo(); return }
        guard let inverse = undoPreview?(), inverse.effect == .undo, inverse.expires > .now else { undoPreview = nil; return }
        requestApproval(inverse)
    }

    @objc func review() {
        guard let panel else { return }
        reviewing = true
        panel.reviewing = true
        Desktop.giveKeys(to: panel)
    }

    func returnToApp() {
        if panel?.isKeyWindow == true { panel?.resignKey() }
        panel?.reviewing = false
        reviewing = false
    }

    private func interrupt() {
        expiry?.cancel()
        preview = nil
        undoPreview = nil
        marks.clear()
        echoWarning = false
        mic = .off
        level = 0
        VoiceSpeaker.shared.stop()
        onStop?()
    }

    @objc func pause() {
        guard canPause else { return }
        session.handle(.pause)
        showPause()
    }

    private func showPause() {
        interrupt()
        instruction = "Paused"
        layout()
        changed()
    }

    @objc func stop() {
        guard panel != nil else { return }
        session.handle(.stop)
        returnToApp()
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
        if let escape { HotKeyCenter.shared.unregister(escape) }
        escape = nil
        transcript = ""
        instruction = ""
        step = ""
        interrupt()
        updateMenu()
        lastAnnouncement = ""
    }

    private func changed() {
        updateMenu()
        switch session.phase {
        case .awaitingHardwareApproval: speakStatus("\(step). Approve \(preview?.effect.rawValue ?? "change"). Physical click required.")
        case .planning: speakStatus("Preparing preview")
        case .acting: speakStatus("Acting. \(step)")
        case .paused: speakStatus("Paused")
        default: break
        }
    }

    private func speakStatus(_ value: String) {
        guard value != lastAnnouncement else { return }
        lastAnnouncement = value
        announce(value)
    }
}
