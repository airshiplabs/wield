import Foundation

/// Validate the open descriptor, including for token and policy reads.
public enum MCPPrivateFile {
    public enum Failure: Error { case unsafe, io }

    static func checked(_ fd: Int32) throws -> stat {
        var info = stat()
        guard fd >= 0, fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_nlink == 1,
              info.st_mode & S_IFMT == S_IFREG, info.st_mode & 0o7777 == 0o600 else { throw Failure.unsafe }
        return info
    }

    public static func read(_ path: String, limit: Int) throws -> Data {
        let fd = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { throw Failure.io }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        guard try checked(fd).st_size <= limit, let data = try file.read(upToCount: limit + 1),
              data.count <= limit else { throw Failure.unsafe }
        return data
    }
}

/// Called serially by the app. The only target labels persisted are local
/// control references. Even a non-secure label can echo text just entered.
public struct MCPAuditLog {
    public enum Verdict: String { case auto, asked, denied }
    let path: String
    let limit: Int
    public init(path: String, limit: Int = 10_000_000) {
        self.path = path
        self.limit = limit
    }

    public func append(agent: String, bundle: String, kind: MCPTool, control: Int?, verdict: Verdict) throws {
        let record = ["timestamp": Date.now.ISO8601Format(), "agent_id": agent, "app": bundle,
                      "action_kind": kind.rawValue, "target_label": control.map { "control #\($0)" } ?? "[redacted]",
                      "verdict": verdict.rawValue]
        let data = try JSONSerialization.data(withJSONObject: record) + [10]
        for attempt in 0...1 {
            let fd = open(path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
            guard fd >= 0 else { throw MCPPrivateFile.Failure.io }
            defer { close(fd) }
            let info = try MCPPrivateFile.checked(fd)
            if info.st_size + Int64(data.count) > limit {
                guard attempt == 0, rename(path, path + ".1") == 0 else { throw MCPPrivateFile.Failure.io }
                continue
            }
            guard data.withUnsafeBytes({ Darwin.write(fd, $0.baseAddress, $0.count) }) == data.count else {
                throw MCPPrivateFile.Failure.io
            }
            return
        }
    }
}
