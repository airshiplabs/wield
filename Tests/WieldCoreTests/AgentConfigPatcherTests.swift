import Foundation
import Testing
@testable import WieldCore

struct AgentConfigPatcherTests {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let token = MCPPolicy.newToken()
    var patcher: AgentConfigPatcher {
        AgentConfigPatcher(home: home, executable: "/Applications/Test Wield.app/Contents/MacOS/Wield")
    }

    private func fixture(_ client: AgentClient, _ original: String) throws -> URL {
        let file = home.appendingPathComponent(try #require(client.config))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(original.utf8).write(to: file)
        return file
    }

    @Test(arguments: [
        (AgentClient.claude, #"{"mcpServers":{}}"#),
        (.claude, #"{"n":12345678901234567890,"nested":{"mcpServers":{"wield":{}}}}"#),
        (.claude, #"{"mcpServers":{"other":{"args":["{\"a\":1}"]}},"s":"😀"}"#),
        (.codex, """
        # model choice
        model = "test"
        [mcp_servers.other]
        command = "/bin/false"
        env = { A = "one", B = 'two' } # inline table
        """),
        (.goose, """
        # existing
        extensions: # built in
          developer:
            enabled: true
            type: builtin
        GOOSE_PROVIDER: local
        """),
        (.goose, "GOOSE_PROVIDER: local\n"),
        (.goose, "extensions:"),
        (.goose, "extensions:\n"),
        (.goose, "extensions:\nGOOSE_PROVIDER: local\n"),
        (.goose, "GOOSE_PROVIDER: local\nextensions:"),
    ])
    func roundTrip(client: AgentClient, original: String) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try fixture(client, original)
        let hash = try #require(MCPPolicy.digest(token))
        try patcher.install(client, token: token, manual: false)
        let patched = try String(contentsOf: file, encoding: .utf8)
        #expect(!patched.contains(token))
        #expect(patched.contains("WIELD_MCP_TOKEN_FILE"))
        #expect(patched.contains("--mcp"))
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        let credential = home.appendingPathComponent(".wield-mcp/" + hash + ".managed")
        #expect(try MCPPrivateFile.read(credential.path, limit: 32) == Data(token.utf8))
        #expect(throws: Error.self) { try patcher.install(client, token: MCPPolicy.newToken(), manual: false) }
        try patcher.remove(client, hash: hash)
        #expect(try Data(contentsOf: file) == Data(original.utf8))
        #expect(!FileManager.default.fileExists(atPath: credential.path))
    }

    @Test func preservesServersAfterCombiningMark() throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let original = #"{"note":"\#u{0301}","mcpServers":{"other":{"command":"/usr/bin/true"}}}"#
        let file = try fixture(.claude, original)
        try patcher.install(.claude, token: token, manual: false)
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        let servers = try #require(root?["mcpServers"] as? [String: [String: Any]])
        #expect(servers["other"]?["command"] as? String == "/usr/bin/true")
        #expect(servers["wield"]?["command"] as? String == patcher.executable)
        try patcher.remove(.claude, hash: #require(MCPPolicy.digest(token)))
        #expect(try Data(contentsOf: file) == Data(original.utf8))
    }

    @Test(arguments: [
        (AgentClient.claude, #"{"note":"\#u{0301}","mcpServers":{"wield":{"command":"/usr/bin/true"}}}"#),
        (.codex, "model = 'a'\u{0301}b'"),
        (.goose, "GOOSE_MODEL: \"\\/\u{0301}\""),
    ])
    func rejectsAmbiguousConfig(client: AgentClient, original: String) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try fixture(client, original)
        #expect(throws: AgentConfigPatcher.Failure.unsupported) {
            try patcher.install(client, token: token, manual: false)
        }
        #expect(try Data(contentsOf: file) == Data(original.utf8))
    }

    @Test(arguments: [
        (AgentClient.claude, "{"),
        (.claude, #"{"mcpServers":{"wi\u0065ld":{}}}"#),
        (.claude, #"{"mcpServers":{},"mcpServers":{}}"#),
        (.codex, "model = { x ="),
        (.codex, "[tools]\na = 1\n[tools.a]"),
        (.codex, "[mcp_servers.wield]\ncommand = 'existing'"),
        (.codex, "model = 'one'\nmodel = 'two'"),
        (.goose, "extensions: [broken"),
        (.goose, "extensions:\n  wield:\n    name: Existing"),
        (.goose, "extensions:\n  other: &anchor\n  alias: *anchor"),
        (.cursor, "{ // keep\n \"mcpServers\": { \"other\": {}, },\n}"),
    ])
    func refusesUnsafeInput(client: AgentClient, original: String) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try fixture(client, original)
        #expect(throws: Error.self) { try patcher.install(client, token: token, manual: false) }
        #expect(try Data(contentsOf: file) == Data(original.utf8))
    }

    @Test(arguments: AgentClient.allCases)
    func manualIsPrivateAndNeverEditsConfig(client: AgentClient) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: false)
        let hash = try #require(MCPPolicy.digest(token))
        try patcher.install(client, token: token, manual: true)
        let snippet = try patcher.snippet(client, hash: hash)
        #expect(!snippet.contains(token) && snippet.contains("WIELD_MCP_TOKEN_FILE"))
        #expect(snippet.contains(#"["--mcp"]"#))
        if client == .cursor || client == .custom || client == .claude {
            let json = try JSONSerialization.jsonObject(with: Data(snippet.utf8)) as? [String: [String: [String: Any]]]
            #expect(json?["mcpServers"]?["wield"]?["args"] as? [String] == ["--mcp"])
        }
        try patcher.remove(client, hash: hash)
        #expect(try FileManager.default.contentsOfDirectory(atPath: home.path) == [".wield-mcp"])
    }

    @Test(arguments: [AgentClient.claude, .codex, .goose])
    func leaveUserEditsAlone(client: AgentClient) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: false)
        try patcher.install(client, token: token, manual: false)
        let url = home.appendingPathComponent(try #require(client.config))
        let edited = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "--mcp", with: "--changed")
        try Data(edited.utf8).write(to: url)
        let hash = try #require(MCPPolicy.digest(token))
        #expect(throws: Error.self) { try patcher.remove(client, hash: hash) }
        #expect(try Data(contentsOf: url) == Data(edited.utf8))
    }

    @Test(arguments: [AgentClient.claude, .codex, .goose])
    func cleanupSurvivesMissingOrUnreadableCredential(client: AgentClient) throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let original = client == .claude ? "{}" : "# existing\n"
        let url = try fixture(client, original)
        for missing in [true, false] {
            let token = MCPPolicy.newToken()
            let hash = try #require(MCPPolicy.digest(token))
            try patcher.install(client, token: token, manual: false)
            let file = home.appendingPathComponent(".wield-mcp/" + hash + ".managed")
            if missing { try FileManager.default.removeItem(at: file) }
            else { #expect(chmod(file.path, 0o400) == 0) }
            #expect(throws: AgentConfigPatcher.Failure.credential) { try patcher.remove(client, hash: hash) }
            #expect(try Data(contentsOf: url) == Data(original.utf8))
        }
    }

    @Test func detectionIsReadOnly() throws {
        defer { try? FileManager.default.removeItem(at: home) }
        for client in AgentClient.allCases {
            #expect(!client.installed(home: home, systemRoot: home))
        }
        #expect(!FileManager.default.fileExists(atPath: home.path))
        _ = try fixture(.codex, "# keep\n")
        #expect(AgentClient.codex.installed(home: home, systemRoot: home))
    }

    @Test func refusesSymlink() throws {
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try fixture(.codex, "# user\n")
        try FileManager.default.createSymbolicLink(at: home.appendingPathComponent(".claude.json"), withDestinationURL: file)
        #expect(throws: Error.self) { try patcher.install(.claude, token: token, manual: false) }
        #expect(try Data(contentsOf: file) == Data("# user\n".utf8))
    }
}
