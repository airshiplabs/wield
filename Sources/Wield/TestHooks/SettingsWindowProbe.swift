#if WIELD_TEST_HOOKS
import AppKit
import CoreImage
import Vision
@preconcurrency import ScreenCaptureKit

@MainActor final class SettingsWindowProbe {
    private let controller = SettingsWindowController()
    let state = AppState()
    let window: NSWindow
    private let root: URL
    private let tabs = ["General", "Voice", "Agents", "Activity"]

    init(root: URL, agents: AgentsModel? = AgentsModel.current()) {
        self.root = root
        window = controller.prepare(appState: state, agents: agents)
        Desktop.show(window)
    }

    func select(_ tab: String) throws {
        guard let item = window.toolbar?.items.first(where: { $0.itemIdentifier.rawValue == tab }),
              item.isEnabled, let action = item.action, item.target === controller,
              NSApp.sendAction(action, to: controller, from: item) else { throw ControlError(tab) }
    }

    private var passive: Bool {
        window.isVisible && window.level == Headless.level && window.ignoresMouseEvents
            && !window.isKeyWindow && !NSApp.isActive && Headless.windowsInView.isEmpty
    }

    // Exercise the same programmatic route as the Activity window.
    private func showActivity() -> Bool {
        state.settingsTab = "Activity"
        controller.show(appState: state)
        return passive && window.toolbar?.selectedItemIdentifier?.rawValue == "Activity"
            && window.contentView.map { (240...310).contains($0.bounds.height) } == true
    }

    func navigation() async throws -> [String: Bool] {
        guard Headless.isOn, let visible = window.screen?.visibleFrame else { throw ControlError("Headless only") }
        var results = ["openActivity": showActivity()]
        let top = window.frame.maxY
        try select("Agents")
        results["top"] = abs(window.frame.maxY - top) <= 1
        window.close()
        results["reopen"] = showActivity()
        window.setFrameOrigin(CGPoint(x: window.frame.minX, y: visible.minY))
        try select("General")
        results["bottom"] = abs(window.frame.minY - visible.minY) <= 1 && visible.contains(window.frame) && passive

        let fallback = SettingsWindowProbe(root: root, agents: nil)
        defer { fallback.window.close() }
        try fallback.select("Agents")
        try await Task.sleep(for: .milliseconds(200))
        fallback.window.contentView?.layoutSubtreeIfNeeded()
        results["unavailable"] = fallback.passive && fallback.window.toolbar?.visibleItems?.map(\.label) == tabs
            && fallback.window.contentView?.bounds.size == CGSize(width: 540, height: 446)
        fallback.state.settingsTab = "Unknown"
        _ = fallback.controller.prepare(appState: fallback.state)
        results["unknown"] = fallback.state.settingsTab == "General"
            && fallback.window.toolbar?.selectedItemIdentifier?.rawValue == "General"
        return results
    }

    private func checkToolbar(_ url: URL, saveRows: Bool) throws -> Bool {
        guard let content = window.contentView else { return false }
        let boundary = content.bounds.height / window.frame.height
        let request = VNRecognizeTextRequest()
        if !saveRows {
            request.regionOfInterest = CGRect(x: 0, y: boundary, width: 1, height: 1 - boundary)
        }
        // Read small permission indicators at Retina scale on 1x displays.
        if saveRows, state.settingsTab == "General", window.backingScaleFactor == 1,
           let source = CIImage(contentsOf: url) {
            let image = source.transformed(by: CGAffineTransform(scaleX: 2, y: 2))
            try VNImageRequestHandler(ciImage: image).perform([request])
        } else {
            try VNImageRequestHandler(url: url).perform([request])
        }
        // Vision reports boxes relative to the region when we request only the toolbar.
        let labels = request.results?.compactMap { observation -> String? in
            guard !saveRows || observation.boundingBox.midY > boundary else { return nil }
            return observation.topCandidates(1).first?.string
        } ?? []
        if saveRows {
            let rows = request.results?.map { [$0.topCandidates(1).first?.string ?? "", String(Double($0.boundingBox.midY))] }
            try JSONEncoder().encode(rows).write(to: url.appendingPathExtension("json"))
        }
        return labels.contains(state.settingsTab)
    }

    // The glass selection needs the window compositor. In a dark bitmap cache it
    // becomes an opaque white mask. Let AppKit print the native titlebar instead.
    private func render(_ frame: NSView, content: NSView, into image: NSBitmapImageRep) throws {
        guard #available(macOS 26, *),
              window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua else {
            frame.cacheDisplay(in: frame.bounds, to: image)
            return
        }
        let pane = content.convert(content.bounds, to: frame)
        let titlebar = frame.bounds.divided(atDistance: pane.height, from: .minYEdge).remainder
        guard let chrome = NSPDFImageRep(data: frame.dataWithPDF(inside: titlebar)),
              let context = NSGraphicsContext(bitmapImageRep: image) else { throw ControlError("Settings frame") }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        frame.displayIgnoringOpacity(pane, in: context)
        guard chrome.draw(in: titlebar) else { throw ControlError("Settings titlebar") }
    }

    // Independently check the real composited window on the live test desktop.
    func captureLiveAgents() async throws -> Bool {
        guard DesktopRegressionProbe.live, Desktop.allowsLiveInput, CGPreflightScreenCaptureAccess(),
              state.settingsTab == "Agents", window.isVisible,
              window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua else { return false }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let own = content.windows.first(where: {
            $0.windowID == window.windowNumber && $0.owningApplication?.processID == getpid()
        }) else { return false }
        let config = SCStreamConfiguration()
        config.ignoreShadowsSingleWindow = true
        if #available(macOS 14.2, *) { config.includeChildWindows = false }
        config.showsCursor = false
        config.width = Int(window.frame.width * window.backingScaleFactor)
        config.height = Int(window.frame.height * window.backingScaleFactor)
        let raw = try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: own), configuration: config)
        guard let png = NSBitmapImageRep(cgImage: raw).representation(using: .png, properties: [:]) else { return false }
        let url = root.appendingPathComponent("Agents-dark-live.png")
        try png.write(to: url)
        return try checkToolbar(url, saveRows: false)
    }

    func capture(_ name: String, ocr: Bool = false, compact: Bool = false) async throws -> Bool {
        guard let content = window.contentView, let frame = content.superview, let toolbar = window.toolbar else {
            throw ControlError("Incomplete Settings window")
        }
        try await Task.sleep(for: .milliseconds(300))
        frame.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        guard let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { throw ControlError(name) }
        try render(frame, content: content, into: image)
        guard let png = image.representation(using: .png, properties: [:]) else { throw ControlError(name) }
        let url = root.appendingPathComponent(name + ".png")
        try png.write(to: url)
        if ocr || compact {
            guard try checkToolbar(url, saveRows: ocr) else { return false }
        }
        guard let scroll: NSScrollView = DesktopRegressionProbe.find(content, { _ in true }),
              let document = scroll.documentView, let visible = window.screen?.visibleFrame else { return false }
        let heights: [String: ClosedRange<CGFloat>] = [
            "General": 560...650, "Voice": 490...570, "Agents": 410...460, "Activity": 240...310,
        ]
        let gap = scroll.contentView.bounds.height - document.bounds.height
        guard !Headless.isOn || passive, window.isVisible, visible.contains(window.frame),
              heights[state.settingsTab]?.contains(content.bounds.height) == true,
              document.bounds.width <= content.bounds.width,
              !compact || (-10...18).contains(gap) else { return false }
        return window.title == "Wield Settings" && window.toolbarStyle == .preference
            && !toolbar.allowsUserCustomization && toolbar.displayMode == .iconAndLabel && toolbar.visibleItems?.map(\.label) == tabs
            && toolbar.items.allSatisfy { $0.image != nil && $0.isEnabled }
            && toolbar.selectedItemIdentifier?.rawValue == state.settingsTab
            && DesktopRegressionProbe.find(frame, { (_: NSTabView) in true }) == nil
            && content.bounds.width == 540 && frame.bounds.size == window.frame.size
    }
}
#endif
