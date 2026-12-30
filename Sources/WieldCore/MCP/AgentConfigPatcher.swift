import Foundation

public enum AgentClient: String, CaseIterable, Sendable {
    case claude, codex, goose, cursor, custom

    public var title: String {
        switch self {
        case .claude: "Claude Code"
        case .codex: "Codex"
        case .goose: "Goose"
        case .cursor: "Cursor"
        case .custom: "Custom MCP agent"
        }
    }

    public var config: String? {
        switch self {
        case .claude: ".claude.json"
        case .codex: ".codex/config.toml"
        case .goose: ".config/goose/config.yaml"
        case .cursor: ".cursor/mcp.json"
        case .custom: nil
        }
    }

    public var automatic: Bool { self != .cursor && self != .custom }

    public func installed(home: URL, systemRoot: URL = URL(fileURLWithPath: "/")) -> Bool {
        guard let config else { return false }
        let files = FileManager.default
        if files.fileExists(atPath: home.appendingPathComponent(config).path) { return true }
        let folders = [systemRoot.appendingPathComponent("opt/homebrew/bin").path,
                       systemRoot.appendingPathComponent("usr/local/bin").path,
                       home.appendingPathComponent(".local/bin").path]
        return folders.contains { files.isExecutableFile(atPath: $0 + "/" + rawValue) } ||
            files.fileExists(atPath: systemRoot.appendingPathComponent("Applications/\(title).app").path)
    }
}

public struct AgentConfigPatcher: Sendable {
    public enum Failure: Error { case unsupported, changed, credential }
    public let home: URL
    let executable: String

    public init(home: URL, executable: String) {
        self.home = home
        self.executable = executable
    }

    private var tokens: URL { home.appendingPathComponent(".wield-mcp") }

    private func credential(_ hash: String, manual: Bool) throws -> URL {
        guard hash.utf8.count == 64, hash.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { throw Failure.credential }
        return tokens.appendingPathComponent(hash + (manual ? ".manual" : ".managed"))
    }

    private func config(_ client: AgentClient, create: Bool) throws -> URL {
        guard client.automatic, let path = client.config else { throw Failure.unsupported }
        var folder = home
        try AgentFile.directory(home, privateOnly: false)
        for name in path.split(separator: "/").dropLast() {
            folder.appendPathComponent(String(name))
            try AgentFile.directory(folder, privateOnly: false, create: create)
        }
        return home.appendingPathComponent(path)
    }

    private func entry(_ client: AgentClient, file: URL) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        func quoted(_ value: String) throws -> String {
            String(decoding: try encoder.encode(value), as: UTF8.self)
        }
        let command = try quoted(executable)
        let token = try quoted(file.path)
        switch client {
        case .codex:
            return """
            [mcp_servers.wield]
            command = \(command)
            args = ["--mcp"]
            env = { WIELD_MCP_TOKEN_FILE = \(token) }
            """
        case .goose:
            return """
              wield:
                enabled: true
                type: stdio
                name: wield
                cmd: \(command)
                args: ["--mcp"]
                envs:
                  WIELD_MCP_TOKEN_FILE: \(token)
            """
        default:
            return """
            "wield":{"type":"stdio","command":\(command),"args":["--mcp"],"env":{"WIELD_MCP_TOKEN_FILE":\(token)}}
            """
        }
    }

    private func adding(_ entry: String, to text: String, client: AgentClient) throws -> String {
        switch client {
        case .claude: try AgentJSON(text).adding(entry)
        case .codex: try AgentTextConfig.codex(text, entry: entry)
        case .goose: try AgentTextConfig.goose(text, entry: entry)
        default: throw Failure.unsupported
        }
    }

    /// Only undo an exact insertion that can be replayed byte for byte.
    private func removing(_ entry: String, from text: String, client: AgentClient) throws -> String {
        let fragments: [String]
        switch client {
        case .claude:
            let wrapper = "\"mcpServers\":{\(entry)}"
            fragments = [wrapper + ",", wrapper, " " + entry + ",", " " + entry]
        case .codex: fragments = ["\n" + entry + "\n"]
        case .goose: fragments = [AgentTextConfig.newExtensions + entry + "\n", entry + "\n", "\n" + entry]
        default: throw Failure.unsupported
        }
        for fragment in fragments {
            guard let range = text.range(of: fragment, options: .literal) else { continue }
            var original = text
            original.removeSubrange(range)
            if let replay = try? adding(entry, to: original, client: client),
               replay.utf8.elementsEqual(text.utf8) { return original }
        }
        throw Failure.changed
    }

    private func text(_ data: Data?, client: AgentClient) throws -> String {
        guard let data else { return client == .claude ? "{}" : "" }
        guard let value = String(data: data, encoding: .utf8) else { throw Failure.unsupported }
        return value
    }

    /// Store the client credential separately. No token in snippets, argv or the policy file.
    public func install(_ client: AgentClient, token: String, manual: Bool) throws {
        guard let hash = MCPPolicy.digest(token) else { throw Failure.credential }
        let file = try credential(hash, manual: manual)
        try AgentFile.directory(tokens, create: true)
        try AgentFile.write(Data(token.utf8), to: file, replacing: nil)
        if manual { return }
        do {
            let url = try config(client, create: true)
            let old = try AgentFile.read(url, privateOnly: false)
            let original = try text(old, client: client)
            let fragment = try entry(client, file: file)
            let result = try adding(fragment, to: original, client: client)
            guard try removing(fragment, from: result, client: client).utf8.elementsEqual(original.utf8) else {
                throw Failure.unsupported
            }
            try AgentFile.write(Data(result.utf8), to: url, replacing: old, privateOnly: false)
            guard try AgentFile.read(url) == Data(result.utf8) else { throw Failure.changed }
        } catch {
            unlink(file.path)
            throw error
        }
    }

    private func verified(_ hash: String) throws -> (file: URL, manual: Bool) {
        try AgentFile.directory(tokens)
        for manual in [false, true] {
            let file = try credential(hash, manual: manual)
            if let data = try AgentFile.read(file), MCPPolicy.digest(String(decoding: data, as: UTF8.self)) == hash {
                return (file, manual)
            }
        }
        throw Failure.credential
    }

    public func snippet(_ client: AgentClient, hash: String) throws -> String {
        let fragment = try entry(client, file: verified(hash).file)
        switch client {
        case .codex: return fragment
        case .goose: return "extensions:\n" + fragment
        default: return "{\"mcpServers\":{\(fragment)}}"
        }
    }

    /// Call only after revoking the token. Manual registrations belong to the user.
    public enum Cleanup { case automatic, manual }

    @discardableResult public func remove(_ client: AgentClient, hash: String) throws -> Cleanup {
        let managed = try credential(hash, manual: false)
        let found = try? verified(hash)
        let removed = found.map { unlink($0.file.path) == 0 } ?? false
        if found?.manual != true, client.automatic {
            let url = try config(client, create: false)
            if let current = try AgentFile.read(url, privateOnly: false) {
                let fragment = try entry(client, file: managed)
                let result = try removing(fragment, from: text(current, client: client), client: client)
                try AgentFile.write(Data(result.utf8), to: url, replacing: current, privateOnly: false)
            }
        }
        guard removed, let found else { throw Failure.credential }
        return found.manual ? .manual : .automatic
    }
}
