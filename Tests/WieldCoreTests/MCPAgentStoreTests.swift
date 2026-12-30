import Foundation
import Testing
@testable import WieldCore

struct MCPAgentStoreTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var store: MCPAgentStore { MCPAgentStore(directory: root) }
    var file: URL { root.appendingPathComponent("agents.json") }

    @Test func issueUpdateAndRevoke() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try store.list().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: root.path))
        let (agent, token) = try store.issue(id: "codex")
        #expect(token.utf8.count == 32 && agent.tokenHash == MCPPolicy.digest(token))
        #expect(agent.apps.isEmpty && agent.readOnly && agent.maxSteps == 25)
        #expect(try !String(contentsOf: file, encoding: .utf8).contains(token))
        let old = try FileHandle(forReadingFrom: file)
        defer { try? old.close() }
        var changed = agent
        changed.readOnly = false
        changed.apps = ["com.example.Editor"]
        changed.expiresAt = Date.now.timeIntervalSince1970 + 300
        changed.maxSteps = 3
        try store.update(agent, to: changed)
        #expect(try JSONDecoder().decode([MCPPolicy.Agent].self, from: old.readToEnd() ?? Data()) == [agent])
        #expect(try MCPPolicy.authenticate(token, in: store.list()) == changed)
        #expect(try FileManager.default.attributesOfItem(atPath: root.path)[.posixPermissions] as? Int == 0o700)
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        #expect(throws: Error.self) { try store.issue(id: "codex") }
        let other = try store.issue(id: "other")
        try store.revoke(changed)
        #expect(throws: Error.self) { try store.update(agent, to: changed) }
        #expect(try MCPPolicy.authenticate(token, in: store.list()) == nil)
        #expect(try store.list() == [other.agent])
    }

    @Test func expiryDeniesCachedAndNewAccess() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let (agent, token) = try store.issue(id: "test", readOnly: false, apps: ["editor"])
        var expired = agent
        expired.expiresAt = Date.now.timeIntervalSince1970
        try store.update(agent, to: expired)
        #expect(try MCPPolicy.authenticate(token, in: store.list()) == nil)
        #expect(expired.denial(bundle: "editor", name: "Editor", writing: false) == "policy: expired")
        #expect(expired.denial(bundle: "editor", name: "Editor", writing: true) == "policy: expired")
        #expect(throws: Error.self) { try store.update(expired, to: agent) }
        try store.revoke(expired)
    }

    @Test func lockEndsWithEditEvenWhileAnotherProcessHoldsACopy() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        var copy: Int32 = -1
        defer { if copy >= 0 { close(copy) } }
        try store.withWriterLock { fd in
            copy = dup(fd)
            try #require(copy >= 0)
            #expect(throws: MCPAgentStore.Failure.busy) { try store.issue(id: "overlap") }
        }
        let issued = try store.issue(id: "next")
        #expect(try store.list() == [issued.agent])
    }

    @Test func refusesUnsafeOrInvalidFiles() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try store.issue(id: "one")
        #expect(chmod(file.path, 0o644) == 0)
        #expect(throws: Error.self) { try store.issue(id: "two") }
        #expect(chmod(file.path, 0o600) == 0)
        try Data("[".utf8).write(to: file)
        #expect(throws: Error.self) { try store.issue(id: "two") }
        #expect(try Data(contentsOf: file) == Data("[".utf8))
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: root.appendingPathComponent("missing"))
        #expect(throws: Error.self) { try store.issue(id: "two") }
        #expect(chmod(root.path, 0o755) == 0)
        #expect(throws: Error.self) { try store.list() }
    }
}
