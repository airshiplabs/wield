import AppKit
import Observation
import WieldCore

@Observable @MainActor
final class ActivityController {
    private let store: ActivityStore
    private let defaults: UserDefaults
    let clock: @Sendable () -> Date
    private let queue = DispatchQueue(label: "Wield.Activity", qos: .utility)
    private var consent: ActivityConsent
    private static let consentKey = "ActivityHistoryState"
    private static let retentionKey = "ActivityHistoryRetentionDays"
    private var viewers = 0
    @ObservationIgnored private var pruneTask: Task<Void, Never>?
    private(set) var retention: ActivityRetention
    private(set) var records = [ActivityRecord]()
    private(set) var busy = false
    private(set) var loadFailed = false
    private(set) var notice: String?
    private(set) var reset = 0
    var enabled: Bool { consent.state == .enabled }
    var pendingPurge: Bool { consent.state == .pendingPurge }
    var token: UInt64? { consent.token }

    init(profile: URL = Profile.directory, defaults: UserDefaults = Profile.defaults,
         domain: String = Profile.defaultsDomain, clock: @escaping @Sendable () -> Date = { .now }) {
        self.clock = clock
        self.defaults = defaults
        store = ActivityStore(profile: profile)
        // Read explicit saved consent only. Launch arguments never opt in.
        let saved = defaults.persistentDomain(forName: domain)
        let state = (saved?[Self.consentKey] as? String).flatMap(ActivityConsent.State.init(rawValue:))
        consent = ActivityConsent(state: state ?? .disabled)
        retention = ActivityRetention(rawValue: saved?[Self.retentionKey] as? Int ?? 30) ?? .month
        if enabled { schedulePruning() }
    }

    private func schedulePruning() {
        pruneTask?.cancel()
        pruneTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(3600)) } catch { return }
                guard let self, enabled else { return }
                reload()
            }
        }
    }

    func opened() {
        viewers += 1
        reload()
    }

    func closed() {
        viewers = max(0, viewers - 1)
        if viewers == 0 {
            records = []
            notice = nil
            loadFailed = false
        }
    }

    func reload() {
        guard enabled, !busy else { return }
        enqueue(.list)
    }

    func enable() {
        guard !pendingPurge, !busy, !enabled else { return }
        consent.enable()
        schedulePruning()
        persist()
        reload()
    }

    private func persist() {
        defaults.set(consent.state.rawValue, forKey: Self.consentKey)
    }

    func record(_ row: ActivityRecord?, token: UInt64?) {
        guard consent.accepts(token), let row else { return }
        enqueue(.append(row))
    }

    func disableAndDelete() {
        guard !busy else { return }
        consent.disable()
        pruneTask?.cancel()
        persist()
        records = []
        reset += 1
        enqueue(.purge)
    }

    func clearAll() {
        guard enabled, !busy else { return }
        consent.clear()
        enqueue(.clear)
    }

    func delete(_ id: UUID) {
        guard enabled, !busy else { return }
        enqueue(.delete(id))
    }

    func changeRetention(_ value: ActivityRetention) {
        guard !busy, !pendingPurge else { return }
        retention = value
        defaults.set(value.rawValue, forKey: Self.retentionKey)
        reload()
    }

    func affected(by value: ActivityRetention) -> Int {
        let cutoff = value.cutoff(now: clock())
        return records.count { $0.timestamp < cutoff }
    }

    private func enqueue(_ operation: ActivityStore.Operation) {
        if operation.isInteractive {
            busy = true
            notice = nil
        }
        queue.async { [weak self, store, consent, retention, clock] in
            let rows = try? store.perform(operation, consent: consent, token: consent.token, retention: retention, now: clock())
            DispatchQueue.main.async { [weak self] in
                guard let self, self.consent.generation == consent.generation else { return }
                self.finished(operation, rows: rows)
            }
        }
    }

    private func finished(_ operation: ActivityStore.Operation, rows: [ActivityRecord]?) {
        if operation.isInteractive { busy = false }
        guard let rows else {
            switch operation {
            case .list: loadFailed = true
            case .purge: notice = "Recording is off. Some history may remain on this Mac."
            case .append: notice = "Activity couldn’t be saved"
            default: notice = "Couldn’t delete activity. Try again."
            }
            return
        }
        if case .purge = operation {
            consent.purged()
            persist()
        }
        if case .clear = operation { reset += 1 }
        loadFailed = false
        records = viewers > 0 ? rows : []
    }

    func copy(_ row: ActivityRecord, to board: NSPasteboard) -> Bool {
        guard enabled, records.contains(row) else { return false }
        board.clearContents()
        return board.setString(row.details, forType: .string)
    }
}

private extension ActivityStore.Operation {
    var isInteractive: Bool {
        if case .append = self { return false }
        return true
    }
}
