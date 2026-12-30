import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSToolbarDelegate {
    private static let panes: [(name: String, symbol: String, height: CGFloat)] = [
        ("General", "gearshape", 580), ("Voice", "mic", 520),
        ("Agents", "person.2", 446), ("Activity", "clock", 270),
    ]
    private let identifiers = panes.map { NSToolbarItem.Identifier($0.name) }
    private var window: NSWindow?
    private var state: AppState?

    func show(appState: AppState) {
        let window = prepare(appState: appState)
        Desktop.activateApp()
        Desktop.show(window)
        Desktop.giveKeys(to: window)
    }

    func prepare(appState: AppState, agents: AgentsModel? = AgentsModel.current()) -> NSWindow {
        if let window {
            select(appState.settingsTab)
            return window
        }
        state = appState
        let created = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 540, height: 580),
                               styleMask: [.titled, .closable], backing: .buffered, defer: false)
        created.title = "Wield Settings"
        created.isReleasedWhenClosed = false
        let toolbar = NSToolbar(identifier: "Settings")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        created.toolbarStyle = .preference
        created.toolbar = toolbar
        created.contentView = NSHostingView(rootView: SettingsView(appState: appState, agents: agents))
        window = created
        select(appState.settingsTab)
        created.center()
        return created
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { identifiers }
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { identifiers }
    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { identifiers }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let pane = Self.panes.first(where: { $0.name == id.rawValue }) else { return nil }
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = pane.name
        item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.name)
        item.target = self
        item.action = #selector(choosePane)
        return item
    }

    @objc private func choosePane(_ item: NSToolbarItem) {
        select(item.itemIdentifier.rawValue)
    }

    private func select(_ name: String) {
        guard let window else { return }
        let pane = Self.panes.first { $0.name == name } ?? Self.panes[0]
        state?.settingsTab = pane.name
        window.toolbar?.selectedItemIdentifier = NSToolbarItem.Identifier(pane.name)
        var frame = window.frameRect(forContentRect: CGRect(x: 0, y: 0, width: 540, height: pane.height))
        let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        if let visible { frame.size.height = min(frame.height, visible.height) }
        frame.origin = CGPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        if let visible { frame.origin.y = max(frame.minY, visible.minY) }
        window.setFrame(window.constrainFrameRect(frame, to: window.screen), display: true)
    }
}
