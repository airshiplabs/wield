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
        // Match the app and the window so the native toolbar draws in the same appearance.
        let original = NSApp.appearance
        defer { NSApp.appearance = original }
        let probe = SettingsWindowProbe(root: directory, agents: model)
        defer { probe.window.close() }
        var results = [String: Bool]()
        for (mode, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            NSApp.appearance = NSAppearance(named: appearance)
            for tab in ["General", "Voice", "Activity", "Agents"] {
                try probe.select(tab)
                let key = "settings-\(mode)-\(tab.lowercased())"
                let rendered = try await probe.capture(key, compact: true)
                results[key] = rendered && probe.state.settingsTab == tab
            }
            model.customName = "my-agent"
            results["settings-\(mode)-custom"] = try await probe.capture("settings-\(mode)-custom", ocr: true)
            model.expandedID = model.customName
            results["settings-\(mode)-manual"] = try await probe.capture("settings-\(mode)-manual", ocr: true)
            model.expandedID = nil
            model.customName = ""
        }
        results["form"] = model.loaded && model.installed.count == 4
            && !NSApp.isActive && !probe.window.isKeyWindow && Headless.windowsInView.isEmpty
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
        results["registered"] = try await probe.capture("agents-registered")
        model.expandedID = agent.id
        for (mode, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            NSApp.appearance = NSAppearance(named: appearance)
            let key = "settings-\(mode)-expanded"
            results[key] = try await probe.capture(key, ocr: true)
        }
        for (key, passed) in try await probe.navigation() { results[key] = passed }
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
