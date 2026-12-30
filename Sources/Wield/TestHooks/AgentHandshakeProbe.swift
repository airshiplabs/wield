#if WIELD_TEST_HOOKS
import Foundation
import WieldCore

enum AgentHandshakeProbe {
    enum End { case peer, update, revoke, expiry }

    // Keep blocking client and server reads off the UI thread.
    static func check(model: AgentsModel, agent: MCPPolicy.Agent, token: String, end: End) async throws -> Bool {
        let folder = model.store.directory
        var pair = [Int32](repeating: -1, count: 2)
        guard socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0 else { throw ControlError("No socket pair") }
        let client = pair[0], server = pair[1]
        let finished = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            defer { close(server); finished.signal() }
            MCPBridge.serve(server, reader: ElementReader(), directory: folder)
        }
        defer { close(client) }
        var timeout = timeval(tv_sec: 3, tv_usec: 0)
        var on: Int32 = 1
        guard setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout.size(ofValue: on))) == 0,
              setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout))) == 0
        else { throw ControlError("No timeout") }
        let initialized = await offload {
            var lines = LocalLines()
            let start = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#
            let ready = #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#
            guard !MCPBridge.connected(agent), LocalLines.send(Data(token.utf8), to: client),
                  LocalLines.send(Data(start.utf8), to: client), let reply = lines.next(client),
                  String(decoding: reply, as: UTF8.self).contains("serverInfo"), !MCPBridge.connected(agent),
                  LocalLines.send(Data(ready.utf8), to: client),
                  lines.next(client, allowEmpty: true) == Data(), MCPBridge.connected(agent) else { return false }
            return true
        }
        guard initialized else { return false }
        switch end {
        case .peer:
            shutdown(client, SHUT_RDWR)
        case .update:
            var changed = agent
            changed.maxSteps = 2
            await model.update(agent, to: changed)
            guard try model.store.list().contains(changed) else { return false }
        case .revoke:
            await model.disconnect(.codex, agent: agent)
        case .expiry:
            guard let expiry = agent.expiresAt else { return false }
            try await Task.sleep(for: .seconds(max(0, expiry - Date.now.timeIntervalSince1970) + 0.05))
            guard !MCPBridge.connected(agent) else { return false }
            shutdown(client, SHUT_RDWR)
        }
        let exited = await offload { finished.wait(timeout: .now() + 2) == .success }
        return exited && !MCPBridge.connected(agent)
    }

    private static func offload(_ operation: @escaping @Sendable () -> Bool) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: operation())
            }
        }
    }
}
#endif
