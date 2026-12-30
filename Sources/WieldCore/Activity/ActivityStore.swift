import Foundation

public enum ActivityRetention: Int, Sendable, CaseIterable {
    case week = 7, fortnight = 14, month = 30

    public func cutoff(now: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -rawValue, to: now) ?? now
    }
}

/// Actions carry the generation at start, including across async approval and model calls.
public struct ActivityConsent: Sendable {
    public enum State: String, Sendable { case disabled, enabled, pendingPurge }
    public private(set) var state: State
    public private(set) var generation: UInt64 = 0
    public var token: UInt64? { state == .enabled ? generation : nil }

    public init(state: State = .disabled) { self.state = state }
    public mutating func enable() {
        guard state == .disabled else { return }
        generation &+= 1
        state = .enabled
    }
    public mutating func clear() { generation &+= 1 }
    public mutating func disable() {
        clear()
        state = .pendingPurge
    }
    public mutating func purged() {
        if state == .pendingPurge { state = .disabled }
    }
    public func accepts(_ captured: UInt64?) -> Bool { captured != nil && captured == token }
}

/// The app orders work on a utility queue. The file lock also serializes independent writers.
public struct ActivityStore: Sendable {
    public static let maxEntries = 1_000
    public static let maxFileBytes = 2 * 1024 * 1024
    public static let maxLineBytes = 1_024

    // Serialize directory creation and removal too. The descriptor lock only exists
    // after the first writer has created and verified the private directory.
    private static let transaction = NSLock()
    private typealias Failure = MCPPrivateFile.Failure
    private let profile: URL
    private let directory: URL
    private let history = "activity.jsonl"
    private let lock = ".activity.lock"
    private let flags = O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC

    public init(profile: URL) {
        self.profile = profile
        directory = profile.appendingPathComponent("Activity")
    }

    public enum Skip: Error { case invalidAppend }

    public enum Operation: Sendable {
        case list, append(ActivityRecord), delete(UUID), clear, purge
    }

    @discardableResult
    public func perform(_ operation: Operation, consent: ActivityConsent, token: UInt64?,
                        retention: ActivityRetention = .month, now: Date = .now,
                        calendar: Calendar = .current) throws -> [ActivityRecord] {
        let purge: Bool
        if case .purge = operation {
            guard consent.state == .pendingPurge else { return [] }
            purge = true
        } else {
            guard consent.accepts(token) else { return [] }
            purge = false
        }
        let cutoff = retention.cutoff(now: now, calendar: calendar)
        var addition: ActivityRecord?
        if case let .append(row) = operation {
            guard row.timestamp >= cutoff, row.timestamp <= now.addingTimeInterval(300),
                  row.actionKind == .askWithoutPointing ||
                    ActivityTarget(bundleID: row.bundleID, name: row.appName) != nil else { throw Skip.invalidAppend }
            addition = row
        }

        Self.transaction.lock()
        defer { Self.transaction.unlock() }
        let create = addition != nil
        var info = stat()
        if !create && lstat(profile.path, &info) != 0 && errno == ENOENT { return [] }
        try AgentFile.directory(profile, privateOnly: false, create: create)
        if !create && lstat(directory.path, &info) != 0 && errno == ENOENT { return [] }
        try AgentFile.directory(directory, create: create)
        let dir = open(directory.path, flags | O_RDONLY | O_DIRECTORY)
        guard dir >= 0 else { throw Failure.unsafe }
        defer { close(dir) }
        guard fstat(dir, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o7777 == 0o700 else {
            throw Failure.unsafe
        }
        let fd = openat(dir, lock, flags | O_RDWR | O_CREAT, 0o600)
        guard fd >= 0 else { throw Failure.unsafe }
        defer { close(fd) }
        _ = try MCPPrivateFile.checked(fd)
        guard flock(fd, LOCK_EX) == 0 else { throw Failure.io }
        _ = try MCPPrivateFile.checked(fd)
        try removeTemps(dir)

        switch operation {
        case .clear, .purge:
            try removeHistory(dir)
            if purge {
                var current = stat()
                guard unlinkat(dir, lock, 0) == 0, lstat(directory.path, &current) == 0,
                      current.st_dev == info.st_dev, current.st_ino == info.st_ino,
                      rmdir(directory.path) == 0 else { throw Failure.io }
            }
            return []
        default: break
        }

        let data = try read(dir)
        var rows: [ActivityRecord] = []
        var seen = Set<UUID>()
        var bytes = 0
        for line in data.split(separator: 10) {
            guard line.count < Self.maxLineBytes, let row = ActivityRecord.decode(line, now: now),
                  row.timestamp >= cutoff, seen.insert(row.id).inserted else { continue }
            if case let .delete(id) = operation, id == row.id { continue }
            rows.append(row)
            bytes += line.count + 1
        }
        var rewrite = bytes != data.count
        if let row = addition, !seen.contains(row.id) { rows.append(row) }
        // Stable sort preserves execution order for events in the same millisecond.
        // Disk is oldest first, the timeline is newest first.
        rows.reverse()
        rows.sort { $0.timestamp > $1.timestamp }
        if rows.count > Self.maxEntries {
            rows.removeLast(rows.count - Self.maxEntries)
            rewrite = true
        }
        // Even at the per-line limit, 1,000 lines fit in the 2 MiB file budget.
        if rewrite {
            try replace(rows, in: dir)
        } else if let addition, !seen.contains(addition.id) {
            let line = try addition.line()
            guard data.count + line.count <= Self.maxFileBytes else { throw Failure.unsafe }
            try write(line, dir: dir, name: history, mode: O_APPEND)
        }
        return rows
    }

    private func read(_ dir: Int32) throws -> Data {
        let fd = openat(dir, history, flags | O_RDONLY)
        if fd < 0 && errno == ENOENT { return Data() }
        guard fd >= 0 else { throw Failure.unsafe }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        let size = try MCPPrivateFile.checked(fd).st_size
        guard size <= Self.maxFileBytes else { throw Failure.unsafe }
        let data = try file.read(upToCount: Self.maxFileBytes + 1) ?? Data()
        guard data.count == size else { throw Failure.io }
        return data
    }

    private func write(_ data: Data, dir: Int32, name: String, mode: Int32) throws {
        let fd = openat(dir, name, flags | O_WRONLY | O_CREAT | mode, 0o600)
        guard fd >= 0 else { throw Failure.unsafe }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        _ = try MCPPrivateFile.checked(fd)
        try file.write(contentsOf: data)
        if mode == O_EXCL { try file.synchronize() }
        try file.close()
    }

    private func replace(_ rows: [ActivityRecord], in dir: Int32) throws {
        if rows.isEmpty { return try removeHistory(dir) }
        var data = Data()
        for row in rows.reversed() { data.append(try row.line()) }
        guard data.count <= Self.maxFileBytes else { throw Failure.unsafe }
        let temp = ".\(UUID().uuidString).tmp"
        defer { unlinkat(dir, temp, 0) }
        try write(data, dir: dir, name: temp, mode: O_EXCL)
        guard renameat(dir, temp, dir, history) == 0 else { throw Failure.io }
    }

    private func removeHistory(_ dir: Int32) throws {
        let fd = openat(dir, history, flags | O_RDONLY)
        if fd < 0 && errno == ENOENT { return }
        guard fd >= 0 else { throw Failure.unsafe }
        defer { close(fd) }
        _ = try MCPPrivateFile.checked(fd)
        guard unlinkat(dir, history, 0) == 0 else { throw Failure.io }
    }

    private func removeTemps(_ dir: Int32) throws {
        let copy = dup(dir)
        guard copy >= 0 else { throw Failure.io }
        guard let stream = fdopendir(copy) else {
            close(copy)
            throw Failure.io
        }
        defer { closedir(stream) }
        while true {
            errno = 0
            guard let entry = readdir(stream) else {
                if errno != 0 { throw Failure.io }
                return
            }
            let name = withUnsafeBytes(of: entry.pointee.d_name) { bytes in
                String(decoding: bytes.prefix(Int(entry.pointee.d_namlen)), as: UTF8.self)
            }
            guard name.hasPrefix("."), name.hasSuffix(".tmp") else { continue }
            guard unlinkat(dir, name, 0) == 0 else { throw Failure.io }
        }
    }
}
