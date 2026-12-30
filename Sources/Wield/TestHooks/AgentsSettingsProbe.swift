#if WIELD_TEST_HOOKS
import SwiftUI
import WieldCore

@MainActor enum AgentsSettingsProbe {
    static func run() async throws -> [String: Bool] {
        guard Headless.isOn, let directory = Profile.verifyDirectory else { throw ControlError("No profile") }
        let files = FileManager.default
        let home = directory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: home, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: home) }
        let model = AgentsModel(directory: home.appendingPathComponent("MCP"), home: home,
                                executable: URL(fileURLWithPath: "/Applications/Wield.app/Contents/MacOS/Wield"))
        let clients: [(AgentClient, String)] = [
            (.claude, #"{"version":1}"#), (.codex, "# keep\n"), (.goose, "extensions:\n  other:\n    enabled: true\n"),
            (.cursor, "{ // keep\n \"mcpServers\": {},\n}"),
        ]
        var fixtures = [URL: Data]()
        for (client, text) in clients {
            guard let path = client.config else { throw ControlError("No config") }
            let url = home.appendingPathComponent(path)
            try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
            fixtures[url] = Data(text.utf8)
        }
        func unchanged() throws -> Bool {
            try fixtures.allSatisfy { try Data(contentsOf: $0.key) == $0.value }
        }
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 540, height: 620),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let view = NSHostingView(rootView: SettingsView(appState: AppState(), agents: model, tab: "Agents"))
        panel.contentView = view
        Desktop.show(panel)
        defer { panel.orderOut(nil) }
        func render(_ name: String) async throws {
            try await Task.sleep(for: .milliseconds(300))
            view.layoutSubtreeIfNeeded()
            guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw ControlError("No bitmap") }
            view.cacheDisplay(in: view.bounds, to: image)
            guard let data = image.representation(using: .png, properties: [:]) else { throw ControlError("No PNG") }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
        try await render("agents-settings")
        var results = [String: Bool]()
        results["form"] = model.loaded && model.installed.count == 4 && view.bounds.size == CGSize(width: 540, height: 620)
            && !NSApp.isActive && !panel.isKeyWindow && Headless.windowsInView.isEmpty
        results["passive"] = try unchanged() && !files.fileExists(atPath: model.store.directory.path)
            && !files.fileExists(atPath: home.appendingPathComponent(".wield-mcp").path)
        model.connect(.codex, draft: MCPPolicy.Agent(id: "codex", tokenHash: ""), manual: false)
        guard let agent = model.agents.first else { return results }
        let tokenURL = home.appendingPathComponent(".wield-mcp/" + agent.tokenHash + ".managed")
        let token = String(decoding: try MCPPrivateFile.read(tokenURL.path, limit: 32), as: UTF8.self)
        results["issue"] = try MCPPolicy.authenticate(token, in: model.store.list()) == agent
            && agent.readOnly && agent.apps.isEmpty && !unchanged()
        try await render("agents-registered")
        model.expandedID = agent.id
        try await render("agents-permissions")
        model.disconnect(.codex, agent: agent)
        results["revoke"] = try MCPPolicy.authenticate(token, in: model.store.list()) == nil
            && unchanged() && !files.fileExists(atPath: tokenURL.path)
        return results
    }
}
#endif
