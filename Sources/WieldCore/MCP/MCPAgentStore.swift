import Foundation

public struct MCPAgentStore: Sendable {
    public typealias Agent = MCPPolicy.Agent
    public enum Failure: Error { case invalid, stale, busy }
    public let directory: URL
    private var file: URL { directory.appendingPathComponent("agents.json") }

    public init(directory: URL) { self.directory = directory }

    public func list() throws -> [Agent] {
        var info = stat()
        if lstat(directory.path, &info) != 0 && errno == ENOENT { return [] }
        try AgentFile.directory(directory)
        return try decode(AgentFile.read(file))
    }

    private func decode(_ data: Data?) throws -> [Agent] {
        guard let data else { return [] }
        return try JSONDecoder().decode([Agent].self, from: data)
    }

    func withWriterLock(_ body: (Int32) throws -> Void) throws {
        try AgentFile.directory(directory, create: true)
        let fd = open(directory.appendingPathComponent(".agents.lock").path,
                      O_RDWR | O_CREAT | O_EXLOCK | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
        guard fd >= 0 else { throw Failure.busy }
        defer {
            // A child can still hold a copy between fork and exec.
            _ = flock(fd, LOCK_UN)
            close(fd)
        }
        _ = try MCPPrivateFile.checked(fd)
        try body(fd)
    }

    private func edit(_ change: (inout [Agent]) throws -> Void) throws {
        try withWriterLock { _ in
            let old = try AgentFile.read(file)
            var agents = try decode(old)
            try change(&agents)
            try AgentFile.write(JSONEncoder().encode(agents), to: file, replacing: old)
        }
    }

    public func issue(id: String, readOnly: Bool = true, apps: Set<String> = [],
                      expiresAt: TimeInterval? = nil, maxSteps: Int = 25) throws -> (agent: Agent, token: String) {
        let token = MCPPolicy.newToken()
        guard let hash = MCPPolicy.digest(token) else { throw Failure.invalid }
        var agent = Agent(id: id, tokenHash: hash)
        agent.readOnly = readOnly
        agent.apps = apps
        agent.expiresAt = expiresAt
        agent.maxSteps = maxSteps
        try edit { agents in
            agents.append(agent)
            guard maxSteps > 0, MCPPolicy.authenticate(token, in: agents) == agent else { throw Failure.invalid }
        }
        return (agent, token)
    }

    public func update(_ original: Agent, to updated: Agent) throws {
        try edit { agents in
            guard let index = agents.firstIndex(of: original), updated.id == original.id,
                  original.tokenHash == updated.tokenHash, original.wallClockLimit == updated.wallClockLimit,
                  !original.expired, updated.maxSteps > 0 else { throw Failure.stale }
            agents[index] = updated
        }
    }

    public func revoke(_ agent: Agent) throws {
        try edit { agents in
            guard agents.contains(agent) else { throw Failure.stale }
            agents.removeAll { $0.tokenHash == agent.tokenHash }
        }
    }
}
