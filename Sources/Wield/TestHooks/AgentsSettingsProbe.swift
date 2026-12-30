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
        let state = AppState()
        state.settingsTab = "Agents"
        let view = NSHostingView(rootView: SettingsView(appState: state, agents: model))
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
        let app = home.appendingPathComponent("Example.app")
        let locale = app.appendingPathComponent("Contents/Resources/en.lproj")
        try files.createDirectory(at: locale, withIntermediateDirectories: true)
        let info = ["CFBundleIdentifier": "test.localized", "CFBundleName": "Example", "CFBundleDevelopmentRegion": "en"]
        try PropertyListEncoder().encode(info).write(to: app.appendingPathComponent("Contents/Info.plist"))
        try Data(#""CFBundleDisplayName" = "Courrier";"#.utf8).write(to: locale.appendingPathComponent("InfoPlist.strings"))
        let aliases = AgentsModel.appNames(at: app)
        model.setApps(aliases + [("example", "Notes"), ("com.apple.Terminal", "Shell"), ("other", "Mail")])
        results["apps"] = aliases.contains { $0.1 == "Courrier" } && model.applicationIDs == ["example"]
        model.connect(.codex, draft: MCPPolicy.Agent(id: "codex", tokenHash: ""), manual: false)
        guard let agent = model.agents.first else { return results }
        let tokenURL = home.appendingPathComponent(".wield-mcp/" + agent.tokenHash + ".managed")
        let token = String(decoding: try MCPPrivateFile.read(tokenURL.path, limit: 32), as: UTF8.self)
        results["issue"] = try MCPPolicy.authenticate(token, in: model.store.list()) == agent
            && agent.readOnly && agent.apps.isEmpty && !unchanged()
        try await render("agents-registered")
        model.expandedID = agent.id
        try await render("agents-permissions")
        let other = AgentsModel(directory: model.store.directory, home: home, executable: URL(fileURLWithPath: "/bin/false"))
        other.discover()
        results["timeout"] = model.status(agent, now: .now.addingTimeInterval(61)) == "Needs attention"
            && other.status(agent, now: .now) == "Needs attention"
        results["close"] = try await AgentHandshakeProbe.check(model: model, agent: agent, token: token, end: .peer)
        results["update"] = try await AgentHandshakeProbe.check(model: model, agent: agent, token: token, end: .update)
        guard let changed = model.agents.first else { return results }
        results["disconnect"] = try await AgentHandshakeProbe.check(model: model, agent: changed, token: token, end: .revoke)
        results["cleanup"] = model.notice == "Access revoked."
        results["revoke"] = try MCPPolicy.authenticate(token, in: model.store.list()) == nil
            && unchanged() && !files.fileExists(atPath: tokenURL.path)
        let short = try model.store.issue(id: "short", expiresAt: Date.now.timeIntervalSince1970 + 2)
        results["expiry"] = try await AgentHandshakeProbe.check(model: model, agent: short.agent, token: short.token, end: .expiry)
        try Data((agent.tokenHash + "\n" + short.agent.tokenHash).utf8).write(to: directory.appendingPathComponent("fixture.hash"))
        try model.store.revoke(short.agent)
        return results
    }
}
#endif
