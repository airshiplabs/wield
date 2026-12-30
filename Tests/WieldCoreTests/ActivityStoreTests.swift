import Foundation
import Testing
@testable import WieldCore

struct ActivityStoreTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var directory: URL { root.appendingPathComponent("Activity") }
    private var file: URL { directory.appendingPathComponent("activity.jsonl") }
    private var store: ActivityStore { ActivityStore(profile: root) }
    private let enabled = ActivityConsent(state: .enabled)
    private let fm = FileManager.default

    private func row(_ date: Date = .now) throws -> ActivityRecord {
        try #require(ActivityRecord(.askWithoutPointing, target: nil, verdict: .notApplicable,
                                    outcome: .completed, timestamp: date))
    }

    @discardableResult
    private func run(_ op: ActivityStore.Operation, days: ActivityRetention = .month,
                     now: Date = .now, calendar: Calendar = .current) throws -> [ActivityRecord] {
        try store.perform(op, consent: enabled, token: enabled.token, retention: days, now: now, calendar: calendar)
    }

    @Test func offByDefaultCreatesZeroFiles() throws {
        var consent = ActivityConsent()
        defer { try? fm.removeItem(at: root) }
        for kind in ActivityActionKind.allCases {
            let record = try #require(ActivityRecord(kind, target: kind == .askWithoutPointing ? nil :
                ActivityTarget(bundleID: "org.editor", name: "Editor"), verdict: .auto, outcome: .completed,
                agentID: kind.surface == .mcp ? "fixture" : nil))
            try store.perform(.append(record), consent: consent, token: consent.token)
        }
        try store.perform(.list, consent: consent, token: consent.token)
        consent.enable()
        let old = consent.token
        consent.clear()
        try store.perform(.append(row()), consent: consent, token: old)
        consent.disable()
        consent.purged()
        consent.enable()
        try store.perform(.append(row()), consent: consent, token: old)
        var info = stat()
        #expect(lstat(directory.path, &info) < 0 && errno == ENOENT)
    }

    @Test func skippedAppendAndEqualTimeOrderSurviveRewrite() throws {
        defer { try? fm.removeItem(at: root) }
        let now = Date(timeIntervalSince1970: 1_730_556_000)
        let records = try (0..<3).map { _ in try row(now) }
        for item in records { try run(.append(item), now: now) }
        let bytes = try Data(contentsOf: file)
        for offset in [301, -31 * 86400] {
            let invalid = try row(now.addingTimeInterval(Double(offset)))
            #expect(throws: ActivityStore.Skip.invalidAppend) { try run(.append(invalid), now: now) }
        }
        #expect(try Data(contentsOf: file) == bytes)
        #expect(try run(.list, now: now) == Array(records.reversed()))
        try run(.delete(records[0].id), now: now)
        #expect(try run(.list, now: now) == [records[2], records[1]])
    }

    @Test func singleDeleteAndClearRemoveBytesFromDisk() throws {
        defer { try? fm.removeItem(at: root) }
        let records = try (0..<3).map { _ in try row() }
        for item in records { try run(.append(item)) }
        try run(.delete(records[1].id))
        let bytes = try Data(contentsOf: file)
        #expect(!bytes.contains(Data(records[1].id.uuidString.utf8)))
        #expect(try run(.list).count == 2)
        try run(.clear)
        #expect(!fm.fileExists(atPath: file.path))
        let last = try row()
        try run(.append(last))
        try run(.delete(last.id))
        #expect(!fm.fileExists(atPath: file.path))
    }

    @Test func disablePurgesDirectoryAndPreservesMCPAudit() throws {
        defer { try? fm.removeItem(at: root) }
        try run(.append(row()))
        let mcp = root.appendingPathComponent("MCP")
        try fm.createDirectory(at: mcp, withIntermediateDirectories: false)
        let audit = mcp.appendingPathComponent("audit.jsonl")
        try MCPAuditLog(path: audit.path).append(agent: "fixture", bundle: "org.editor", kind: .type,
                                                control: 12, verdict: .asked)
        let bytes = try Data(contentsOf: audit)
        var before = stat()
        #expect(lstat(audit.path, &before) == 0)
        try run(.clear)
        try run(.append(row()))
        try bytes.write(to: directory.appendingPathComponent(".old.tmp"))
        var consent = enabled
        consent.disable()
        try store.perform(.purge, consent: consent, token: nil)
        var after = stat()
        #expect(lstat(directory.path, &after) < 0 && errno == ENOENT)
        #expect(lstat(audit.path, &after) == 0 && after.st_ino == before.st_ino)
        #expect(try Data(contentsOf: audit) == bytes)
    }

    @Test func failedPurgeStaysDisabled() throws {
        defer { try? fm.removeItem(at: root) }
        try run(.append(row()))
        var consent = enabled
        let obstacle = directory.appendingPathComponent("unrelated")
        try Data().write(to: obstacle)
        consent.disable()
        #expect(throws: (any Error).self) { try store.perform(.purge, consent: consent, token: nil) }
        consent.enable()
        #expect(consent.state == .pendingPurge)
        try store.perform(.append(row()), consent: consent, token: enabled.token)
        #expect(!fm.fileExists(atPath: file.path))
        try fm.removeItem(at: obstacle)
        try store.perform(.purge, consent: consent, token: nil)
        consent.purged()
        #expect(consent.state == .disabled)
    }

    @Test func rejectsSymlinkHardlinkBadModeAndForeignPerms() throws {
        defer { try? fm.removeItem(at: root) }
        try run(.append(row()))
        let copy = root.appendingPathComponent("copy")
        try fm.moveItem(at: file, to: copy)
        let original = try Data(contentsOf: copy)
        try fm.createSymbolicLink(at: file, withDestinationURL: copy)
        #expect(throws: (any Error).self) { try run(.append(row())) }
        try fm.removeItem(at: file)
        try fm.linkItem(at: copy, to: file)
        #expect(throws: (any Error).self) { try run(.list) }
        try fm.removeItem(at: file)
        #expect(mkfifo(file.path, 0o600) == 0)
        #expect(throws: (any Error).self) { try run(.list) }
        try fm.removeItem(at: file)
        #expect(try Data(contentsOf: copy) == original)
        try fm.moveItem(at: copy, to: file)
        #expect(chmod(file.path, 0o644) == 0)
        #expect(throws: (any Error).self) { try run(.list) }
        #expect(chmod(file.path, 0o600) == 0)
        try Data(count: ActivityStore.maxFileBytes + 1).write(to: file)
        #expect(throws: (any Error).self) { try run(.list) }
        try fm.moveItem(at: directory, to: copy)
        try fm.createSymbolicLink(at: directory, withDestinationURL: copy)
        #expect(throws: (any Error).self) { try run(.clear) }
    }

    @Test func sensitiveAppsTableDroppedOnWriteAndRead() throws {
        defer { try? fm.removeItem(at: root) }
        let safe = try #require(ActivityTarget(bundleID: "org.editor", name: "Editor"))
        let good = try #require(ActivityRecord(.pointAsk, target: safe, verdict: .notApplicable, outcome: .completed))
        try run(.append(good))
        var bytes = Data()
        for name in ["Terminal", "Courrier", "ターミナル", "キーチェーンアクセス", "Systemeinstellungen",
                     "Slack", "1Password", "Schlüsselbundverwaltung", "Messages", "Notes sk-ant-example"] {
            #expect(ActivityTarget(bundleID: safe.bundleID, name: name) == nil)
            let line = try String(decoding: good.line(), as: UTF8.self).replacingOccurrences(of: "Editor", with: name)
            bytes.append(Data(line.utf8))
        }
        for bundle in ["com.apple.Terminal", "com.apple.mail", "com.1password.app", "com.tinyspeck.slackmacgap",
                       "com.apple.systempreferences", "org.whispersystems.signal-desktop"] {
            #expect(ActivityTarget(bundleID: bundle, name: "Editor") == nil)
            let line = try String(decoding: good.line(), as: UTF8.self).replacingOccurrences(of: safe.bundleID, with: bundle)
            bytes.append(Data(line.utf8))
        }
        bytes.append(try good.line())
        bytes.append(Data(repeating: 65, count: 1_025))
        bytes.append(10)
        bytes.append(try row().line())
        try bytes.write(to: file)
        #expect(try run(.list).count == 2)
        #expect(!String(decoding: try Data(contentsOf: file), as: UTF8.self).contains("sk-ant-"))
    }

    @Test func retentionEntryAndByteCapsRewriteAtomicallyWithZeroShadowFiles() throws {
        defer { try? fm.removeItem(at: root) }
        try run(.append(row()))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        for month in [3, 11] {
            let now = try #require(calendar.date(from: DateComponents(year: 2025, month: month,
                day: month == 3 ? 11 : 4, hour: 12)))
            for retention in ActivityRetention.allCases {
                let cutoff = retention.cutoff(now: now, calendar: calendar)
                #expect(now.timeIntervalSince(cutoff) != Double(retention.rawValue * 86400))
                let keep = try row(cutoff)
                try (row(cutoff.addingTimeInterval(-1)).line() + keep.line()).write(to: file)
                let kept = try run(.list, days: retention, now: now, calendar: calendar)
                #expect(kept == [keep])
                #expect(try run(.list, now: now, calendar: calendar) == [keep])
            }
        }
        var data = Data()
        let sample = try row()
        let line = String(decoding: try sample.line(), as: UTF8.self)
        for _ in 0..<1050 {
            data.append(contentsOf: line.replacingOccurrences(of: sample.id.uuidString, with: UUID().uuidString).utf8)
        }
        try data.write(to: file)
        #expect(try run(.list).count == 1000)
        #expect(try Data(contentsOf: file).count <= ActivityStore.maxFileBytes)
        #expect(try fm.contentsOfDirectory(atPath: directory.path).sorted() == [".activity.lock", "activity.jsonl"])
    }

    @Test func concurrentAppendsAndDeletesPreserveIntegrity() async throws {
        defer { try? fm.removeItem(at: root) }
        let records = try (0..<8).map { _ in try row() }
        let store = store, consent = enabled
        try await withThrowingTaskGroup(of: Void.self) { group in
            for (index, item) in records.enumerated() {
                group.addTask {
                    try store.perform(.append(item), consent: consent, token: consent.token)
                    try store.perform(index.isMultiple(of: 2) ? .delete(item.id) : .list,
                                      consent: consent, token: consent.token)
                }
            }
            try await group.waitForAll()
        }
        let expected = Set(records.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? nil : $0.element.id })
        let lines = try Data(contentsOf: file).split(separator: 10)
        #expect(lines.count == expected.count)
        #expect(Set(lines.compactMap { ActivityRecord.decode($0, now: .now)?.id }) == expected)
        #expect(try Set(run(.list).map(\.id)) == expected)
        for url in [directory, file, directory.appendingPathComponent(".activity.lock")] {
            var info = stat()
            #expect(lstat(url.path, &info) == 0)
            #expect(info.st_mode & 0o7777 == (url == directory ? 0o700 : 0o600))
        }
    }
}
