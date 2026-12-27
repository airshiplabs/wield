import AppKit
import WieldCore

final class AnnotationOverlayWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(screen: NSScreen, marks: [Mark], preview: Bool) {
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        setAccessibilityElement(false)
        setAccessibilityChildren([])
        let view = Canvas(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.setAccessibilityElement(false)
        view.marks = marks
        view.preview = preview
        contentView = view
        setFrame(screen.frame, display: false)
    }

    enum Mark {
        case outline(CGRect)
        case arrow(CGPoint, CGPoint)
        case label(CGRect, Int, String)

        @MainActor static let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
    }

    private final class Canvas: NSView {
        var marks: [Mark] = []
        var preview = false
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidChangeEffectiveAppearance() { needsDisplay = true }

        override func draw(_ dirtyRect: NSRect) {
            guard let window else { return }
            let width: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 3 : 2
            let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let ink: NSColor = dark ? .white : .black
            let paper: NSColor = dark ? .black : .white
            func stroke(_ path: NSBezierPath) {
                path.lineWidth = width + 2
                paper.setStroke()
                path.stroke()
                path.lineWidth = width
                ink.setStroke()
                path.stroke()
            }
            for mark in marks {
                switch mark {
                case .outline(let rect):
                    let local = window.convertFromScreen(rect.insetBy(dx: -3, dy: -3))
                    let path = NSBezierPath(roundedRect: backingAlignedRect(local, options: .alignAllEdgesNearest),
                                            xRadius: 5, yRadius: 5)
                    if preview { path.setLineDash([6, 4], count: 2, phase: 0) }
                    stroke(path)
                case let .arrow(from, to):
                    let a = window.convertPoint(fromScreen: from), b = window.convertPoint(fromScreen: to)
                    let angle = atan2(b.y - a.y, b.x - a.x)
                    guard hypot(b.x - a.x, b.y - a.y) > 11 else { continue }
                    let tip = CGPoint(x: b.x - 4 * cos(angle), y: b.y - 4 * sin(angle))
                    let path = NSBezierPath()
                    path.move(to: a)
                    path.line(to: tip)
                    for delta in [-0.5, 0.5] {
                        path.move(to: tip)
                        path.line(to: CGPoint(x: tip.x - 7 * cos(angle + delta), y: tip.y - 7 * sin(angle + delta)))
                    }
                    stroke(path)
                case let .label(frame, number, text):
                    let box = window.convertFromScreen(frame)
                    let path = NSBezierPath(roundedRect: box, xRadius: 12, yRadius: 12)
                    paper.setFill()
                    path.fill()
                    ink.setStroke()
                    path.stroke()
                    let circle = CGRect(x: box.minX + 1, y: box.minY + 1, width: 22, height: 22)
                    ink.setFill()
                    NSBezierPath(ovalIn: circle).fill()
                    func draw(_ string: String, in rect: CGRect, color: NSColor) {
                        let attrs: [NSAttributedString.Key: Any] = [.font: Mark.font, .foregroundColor: color]
                        let size = string.size(withAttributes: attrs)
                        string.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
                                    withAttributes: attrs)
                    }
                    draw(String(number), in: circle, color: paper)
                    if !text.isEmpty {
                        draw(text, in: CGRect(x: box.minX + 24, y: box.minY, width: box.width - 24, height: 24), color: ink)
                    }
                }
            }
        }
    }
}

@MainActor
final class VoiceAnnotations: NSObject {
    private(set) var windows: [AnnotationOverlayWindow] = []
    private var expiry: Task<Void, Never>?
    private var scroll: [Any] = []
    var onDrift: (() -> Void)?

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(drift),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(drift),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    @objc func drift() {
        clear()
        onDrift?()
    }

    func scrolled(in window: NSWindow?, bar: VoiceBarPanel) {
        if window !== bar { drift() }
    }

    func clear() {
        expiry?.cancel()
        expiry = nil
        scroll.forEach { NSEvent.removeMonitor($0) }
        scroll.removeAll()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }

    /// Only the coordinator can validate a capture's ID, step, display set and protected regions.
    func show(_ plan: AnnotationPlan, capture: CGRect, bar: VoiceBarPanel, preview: Bool,
              isCurrentAndSafe: @escaping @MainActor () -> Bool) {
        clear()
        let screens = NSScreen.screens
        guard isCurrentAndSafe(), !capture.isEmpty, !capture.isInfinite, bar.isVisible,
              [capture.minX, capture.maxX, capture.minY, capture.maxY].allSatisfy(\.isFinite),
              let height = screens.first?.frame.height else { return }
        let bounds = ScreenGeometry.flipped(capture, primaryScreenHeight: height)
        let displays = screens.filter { $0.frame.intersects(bounds) }
        func point(_ point: CGPoint) -> CGPoint {
            ScreenGeometry.annotation(CGRect(origin: point, size: .zero), capture: capture, primaryHeight: height).origin
        }
        var marks: [AnnotationOverlayWindow.Mark] = []
        var obstacles = [bar.frame]
        var labels: [(CGRect, String)] = []
        var highlights: [CGRect] = []
        for annotation in plan.annotations {
            switch annotation {
            case .highlight(let rect):
                let box = ScreenGeometry.annotation(rect, capture: capture, primaryHeight: height)
                marks.append(.outline(box))
                highlights.append(box)
                obstacles.append(box.insetBy(dx: -6, dy: -6))
            case let .arrow(from, to): marks.append(.arrow(point(from), point(to)))
            case let .callout(anchor, label), let .badge(anchor, label):
                let target = CGRect(origin: point(anchor), size: .zero).insetBy(dx: -2, dy: -2)
                labels.append((target, label))
                obstacles.append(target)
            }
        }
        for (index, pair) in labels.enumerated() {
            let (anchor, label) = pair
            let box = highlights.first(where: { $0.contains(anchor) }) ?? anchor
            func area(_ screen: NSScreen) -> CGFloat {
                let intersection = box.intersection(screen.frame)
                return intersection.width * intersection.height
            }
            guard let display = displays.max(by: { area($0) < area($1) }), area(display) > 0 else { continue }
            let target = box.intersection(display.frame)
            let width = ceil(label.size(withAttributes: [.font: AnnotationOverlayWindow.Mark.font]).width)
            for (text, size) in [(label, width + 40), ("", CGFloat(24))] {
                if let frame = ScreenGeometry.labelFrame(size: CGSize(width: size, height: 24), target: target,
                                                         visible: display.visibleFrame.insetBy(dx: 2, dy: 2),
                                                         obstacles: obstacles) {
                    obstacles.append(frame.insetBy(dx: -2, dy: -2))
                    marks.append(.label(frame, index + 1, text))
                    break
                }
            }
        }
        for display in displays {
            let window = AnnotationOverlayWindow(screen: display, marks: marks, preview: preview)
            precondition(window.ignoresMouseEvents && !window.canBecomeKey && window.level == .floating)
            windows.append(window)
            Desktop.show(window)
        }
        Desktop.show(bar)
        if Desktop.allowsLiveInput {
            if let global = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] _ in
                self?.drift()
            }) { scroll.append(global) }
            if let local = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
                self?.scrolled(in: event.window, bar: bar)
                return event
            }) { scroll.append(local) }
        }
        let deadline = ContinuousClock.now + .seconds(plan.ttl)
        expiry = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(until: min(deadline, .now + .milliseconds(100)), clock: .continuous) }
                catch { return }
                if !isCurrentAndSafe() { self?.drift(); return }
                if ContinuousClock.now >= deadline { self?.clear(); return }
            }
        }
    }
}
