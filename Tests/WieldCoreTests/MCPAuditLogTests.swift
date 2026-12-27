import Foundation
import Testing
@testable import WieldCore

struct MCPAuditLogTests {
    @Test func privateRotatedRecords() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appendingPathComponent("audit").path
        let log = MCPAuditLog(path: path, limit: 260)
        for verdict in [MCPAuditLog.Verdict.asked, .denied] {
            try log.append(agent: "agent", bundle: "fixture", kind: .type, control: 2, verdict: verdict)
        }
        for file in [path, path + ".1"] {
            let data = try MCPPrivateFile.read(file, limit: 260)
            let record = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
            #expect(Set(record.keys) == ["timestamp", "agent_id", "app", "action_kind", "target_label", "verdict"])
            #expect(record["target_label"] == "control #2")
        }
        try FileManager.default.createSymbolicLink(atPath: path + ".link", withDestinationPath: path)
        #expect(throws: MCPPrivateFile.Failure.self) { try MCPPrivateFile.read(path + ".link", limit: 260) }
        #expect(chmod(path, 0o644) == 0)
        #expect(throws: MCPPrivateFile.Failure.self) { try MCPPrivateFile.read(path, limit: 260) }
    }
}
