#if WIELD_TEST_HOOKS
import AppKit
import Vision

@MainActor final class SettingsWindowProbe {
    private let controller = SettingsWindowController()
    let state = AppState()
    let window: NSWindow
    private let root: URL
    private let tabs = ["General", "Voice", "Agents", "Activity"]

    init(root: URL, agents: AgentsModel? = nil) {
        self.root = root
        window = controller.prepare(appState: state, agents: agents)
        Desktop.show(window)
    }

    func select(_ tab: String) throws {
        guard let item = window.toolbar?.items.first(where: { $0.itemIdentifier.rawValue == tab }),
              item.isEnabled, let action = item.action, item.target === controller,
              NSApp.sendAction(action, to: controller, from: item) else { throw ControlError(tab) }
    }

    func reopenActivity() -> Bool {
        window.close()
        state.settingsTab = "Activity"
        controller.show(appState: state)
        return window.isVisible && window.toolbar?.selectedItemIdentifier?.rawValue == "Activity"
            && window.contentView.map { (240...310).contains($0.bounds.height) } == true
    }

    func capture(_ name: String, ocr: Bool = false, compact: Bool = false) async throws -> Bool {
        guard let content = window.contentView, let frame = content.superview, let toolbar = window.toolbar else {
            throw ControlError("Incomplete Settings window")
        }
        try await Task.sleep(for: .milliseconds(300))
        frame.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        guard let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { throw ControlError(name) }
        frame.cacheDisplay(in: frame.bounds, to: image)
        guard let png = image.representation(using: .png, properties: [:]) else { throw ControlError(name) }
        let url = root.appendingPathComponent(name + ".png")
        try png.write(to: url)
        if ocr {
            let request = VNRecognizeTextRequest()
            try VNImageRequestHandler(url: url).perform([request])
            let rows = request.results?.map { [$0.topCandidates(1).first?.string ?? "", String(Double($0.boundingBox.midY))] }
            try JSONEncoder().encode(rows).write(to: url.appendingPathExtension("json"))
        }
        guard let scroll: NSScrollView = DesktopRegressionProbe.find(content, { _ in true }),
              let document = scroll.documentView, let visible = window.screen?.visibleFrame else { return false }
        let heights: [String: ClosedRange<CGFloat>] = [
            "General": 560...650, "Voice": 490...570, "Agents": 410...460, "Activity": 240...310,
        ]
        let gap = scroll.contentView.bounds.height - document.bounds.height
        let safe = !Headless.isOn || (window.level == Headless.level && window.ignoresMouseEvents
            && !window.isKeyWindow && !NSApp.isActive && Headless.windowsInView.isEmpty)
        guard safe, window.isVisible, visible.contains(window.frame),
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
