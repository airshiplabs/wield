import Foundation
import os
import WieldCore

enum MCPBridge {
    private static let sessions = OSAllocatedUnfairLock(initialState: [Int32: MCPPolicy.Agent]())

    static func connected(_ agent: MCPPolicy.Agent) -> Bool {
        !agent.expired && sessions.withLock { $0.values.contains(agent) }
    }

    static var directory: URL? {
        let root = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Wield", isDirectory: true)
        #if WIELD_TEST_HOOKS
        guard let suffix = ProcessInfo.processInfo.environment["WIELD_VERIFY_MCP"],
              UUID(uuidString: suffix) != nil else { return nil }
        return root.appendingPathComponent("v-" + String(suffix.prefix(12)), isDirectory: true)
        #else
        return root.appendingPathComponent("MCP", isDirectory: true)
        #endif
    }

    private static func token() -> String? {
        let env = ProcessInfo.processInfo.environment
        if let token = env["WIELD_MCP_TOKEN"] { return token }
        guard let path = env["WIELD_MCP_TOKEN_FILE"],
              let data = try? MCPPrivateFile.read(path, limit: 34) else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .newlines)
    }

    /// Only the dedicated CLI process enters this loop. Do not initialize
    /// AppKit, launch the app, or pass the credential in argv.
    static func run() {
        signal(SIGPIPE, SIG_IGN)
        var input = LocalLines()
        var replies = LocalLines()
        var socket: Int32?
        defer { if let socket { close(socket) } }
        while let request = input.next(STDIN_FILENO) {
            func fail(_ message: String) {
                if let error = MCPProtocol.transportError(request, message) {
                    _ = LocalLines.send(error, to: STDOUT_FILENO)
                }
            }
            if socket == nil {
                guard let token = token(), MCPPolicy.digest(token) != nil else { return fail("Authentication required") }
                guard let directory, let fd = try? LocalSocketServer.client(directory.appendingPathComponent("mcp.sock").path)
                else { return fail("Wield is not running") }
                socket = fd
                guard LocalLines.send(Data(token.utf8), to: fd) else { return fail("Connection closed") }
            }
            guard let socket, LocalLines.send(request, to: socket),
                  let reply = replies.next(socket, limit: MCPProtocol.replyLimit, allowEmpty: true)
            else { return fail("Connection closed") }
            if reply.isEmpty { continue } // internal acknowledgement of a notification
            guard let object = try? JSONSerialization.jsonObject(with: reply) as? [String: Any],
                  object["jsonrpc"] as? String == "2.0", object["id"] != nil,
                  (object["result"] != nil) != (object["error"] != nil) else { return fail("Invalid reply") }
            guard LocalLines.send(MCPProtocol.json(object), to: STDOUT_FILENO) else { return }
        }
    }
}

extension MCPBridge {
    @MainActor static func start(reader: ElementReader) throws {
        #if WIELD_TEST_HOOKS
        guard Headless.isOn else { return }
        #endif
        guard let directory else { return }
        let parent = directory.deletingLastPathComponent().path
        var info = stat()
        guard (mkdir(parent, 0o700) == 0 || errno == EEXIST), lstat(parent, &info) == 0,
              info.st_mode & S_IFMT == S_IFDIR, info.st_uid == geteuid(), info.st_mode & 0o022 == 0
        else { throw LocalSocketServer.Failure.directory }
        try LocalSocketServer.start(directory.appendingPathComponent("mcp.sock").path) { fd in
            var lines = LocalLines()
            guard let auth = lines.next(fd, limit: 32), let token = String(data: auth, encoding: .utf8),
                  let agent = authenticate(token, directory: directory) else { return }
            let session = MCPConnection()
            defer { sessions.withLock { $0[fd] = nil } }
            var initialized = false
            while let request = lines.next(fd) {
                guard authenticate(token, directory: directory) == agent else {
                    if let error = MCPProtocol.transportError(request, "Unauthorized") {
                        _ = LocalLines.send(error, to: fd)
                    }
                    return
                }
                let done = DispatchSemaphore(value: 0)
                let sent = OSAllocatedUnfairLock(initialState: false)
                Task.detached {
                    let reply = await session.reply(request, agent: agent, reader: reader, directory: directory) {
                        LocalSocketServer.connected(fd) && authenticate(token, directory: directory) == agent
                    }
                    let ok = LocalLines.send(reply ?? Data(), to: fd)
                    sent.withLock { $0 = ok }
                    done.signal()
                }
                done.wait()
                if !sent.withLock({ $0 }) { return }
                if !initialized, session.initialized.withLock({ $0 }) {
                    sessions.withLock { $0[fd] = agent }
                    initialized = true
                }
            }
        }
    }

    private static func authenticate(_ token: String, directory: URL) -> MCPPolicy.Agent? {
        let path = directory.appendingPathComponent("agents.json").path
        guard let data = try? MCPPrivateFile.read(path, limit: 1 << 20),
              let agents = try? JSONDecoder().decode([MCPPolicy.Agent].self, from: data) else { return nil }
        return MCPPolicy.authenticate(token, in: agents)
    }
}

@MainActor private final class MCPConnection {
    nonisolated init() {}
    private let rpc = MCPProtocol()
    nonisolated let initialized = OSAllocatedUnfairLock(initialState: false)
    private var accepted = false
    private var executor: MCPToolExecutor?

    func reply(_ request: Data, agent: MCPPolicy.Agent, reader: ElementReader, directory: URL,
               authorized: @escaping @Sendable () -> Bool) async -> Data? {
        if executor == nil {
            executor = MCPToolExecutor(agent: agent, reader: reader, directory: directory, authorized: authorized)
        }
        let response = await rpc.respond(request) { call in
            guard let executor = self.executor else { return MCPResult("Unavailable", failed: true) }
            return await executor.execute(call)
        }
        if !accepted, let response,
           let object = try? JSONSerialization.jsonObject(with: response) as? [String: Any],
           let result = object["result"] as? [String: Any], result["serverInfo"] != nil {
            accepted = true
        } else if accepted, response == nil,
                  let message = try? JSONSerialization.jsonObject(with: request) as? [String: Any],
                  message["method"] as? String == "notifications/initialized" {
            initialized.withLock { $0 = true }
        }
        return response
    }
}
