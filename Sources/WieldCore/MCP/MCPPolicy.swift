import CoreGraphics
import CryptoKit
import Foundation

public enum MCPPolicy {
    public static func newToken() -> String {
        SymmetricKey(size: .bits128).withUnsafeBytes { hex($0) }
    }

    private static func hex(_ bytes: some Sequence<UInt8>) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    public static func digest(_ token: String) -> String? {
        guard token.utf8.count == 32, token.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
        else { return nil }
        return hex(SHA256.hash(data: Data(token.utf8)))
    }

    public static func authenticate(_ token: String, in agents: [Agent]) -> Agent? {
        guard let hash = digest(token) else { return nil }
        let found = agents.filter { $0.tokenHash == hash }
        guard found.count == 1, let agent = found.first, !agent.expired, !agent.id.isEmpty,
              agent.id.utf8.count <= 64, agents.count(where: { $0.id == agent.id }) == 1,
              agent.id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) })
        else { return nil }
        return agent
    }

    public struct Agent: Codable, Sendable, Equatable {
        public let id: String
        public let tokenHash: String
        public var apps = Set<String>()
        public var readOnly = true
        public var maxSteps = 25
        public var wallClockLimit = 600

        public var expiresAt: TimeInterval?
        public var expired: Bool {
            guard let expiresAt else { return false }
            return !expiresAt.isFinite || Date.now.timeIntervalSince1970 >= expiresAt
        }

        enum CodingKeys: String, CodingKey {
            case id, apps
            case expiresAt = "expires_at"
            case tokenHash = "token_hash", readOnly = "read_only"
            case maxSteps = "max_steps_per_task", wallClockLimit = "wall_clock_limit"
        }

        public init(id: String, tokenHash: String) {
            self.id = id
            self.tokenHash = tokenHash
        }

        public init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            tokenHash = try fields.decode(String.self, forKey: .tokenHash)
            expiresAt = try fields.decodeIfPresent(TimeInterval.self, forKey: .expiresAt)
            apps = try fields.decodeIfPresent(Set<String>.self, forKey: .apps) ?? apps
            readOnly = try fields.decodeIfPresent(Bool.self, forKey: .readOnly) ?? readOnly
            maxSteps = try fields.decodeIfPresent(Int.self, forKey: .maxSteps) ?? maxSteps
            wallClockLimit = try fields.decodeIfPresent(Int.self, forKey: .wallClockLimit) ?? wallClockLimit
        }

        public func denial(bundle: String, name: String, writing: Bool) -> String? {
            if expired { return "policy: expired" }
            if SensitiveApps.contains(bundleIdentifier: bundle, name: name) { return "sensitive-app" }
            if writing && readOnly { return "policy: read-only" }
            return apps.contains(bundle) ? nil : "policy: app"
        }
    }

    /// One task per authenticated transport. A client-supplied session name
    /// cannot reset the step count, expiry, or paused state.
    public struct TaskBudget {
        private let start: TimeInterval
        private var steps = 0
        public init(start: TimeInterval) { self.start = start }

        public func deadline(_ agent: Agent) -> TimeInterval {
            min(start + Double(agent.wallClockLimit), agent.expiresAt ?? .infinity)
        }

        public func expired(_ agent: Agent, now: TimeInterval) -> Bool {
            now < start || now >= deadline(agent)
        }

        public mutating func consume(_ agent: Agent, now: TimeInterval) -> String? {
            guard !expired(agent, now: now) else { return "policy: time limit" }
            guard steps < agent.maxSteps else { return "policy: step limit" }
            steps += 1
            return nil
        }
    }

    public struct Owners {
        private var held = Set<String>()
        public init() {}
        public mutating func acquire(_ app: String) -> Bool { held.insert(app).inserted }
        public mutating func release(_ app: String) { held.remove(app) }
    }

    /// Identity of the window a session grant was approved for.
    public struct Window: Equatable, Sendable {
        public let pid: Int32
        public let id: UInt64
        public let bounds: CGRect
        public init(pid: Int32, id: UInt64, bounds: CGRect) {
            self.pid = pid
            self.id = id
            self.bounds = bounds
        }
    }

    /// Kept alongside the exact captured window, never serialized.
    public struct Grant {
        public private(set) var window: Window
        public var pid: Int32 { window.pid }
        private let start: TimeInterval
        public var deadline: TimeInterval { start + 300 }
        private var remaining = 10
        public init(window: Window, start: TimeInterval) {
            self.window = window
            self.start = start
        }
        /// Keep the grant only when the captured window is the approved one.
        /// The stored window stays as it was approved.
        public func refresh(_ window: Window) -> Bool {
            window == self.window
        }
        public mutating func use(window: Window, now: TimeInterval) -> Bool {
            guard window == self.window, now >= start, now < deadline, remaining > 0 else { return false }
            remaining -= 1
            return true
        }
    }

    /// Keep a session grant only when look recaptures the same window and input did not pause.
    public static func grant(afterLook grant: Grant?, keep: Bool, captured: Window) -> Grant? {
        guard let grant, keep, grant.refresh(captured) else { return nil }
        return grant
    }

    public static func changesForm(_ step: ActionStep, target: StepTarget) -> Bool {
        !TaskLoop.changesNoFormValue(step, target: target)
    }

    public static func judge(_ step: ActionStep, target: StepTarget, changed: Bool) -> StepRisk.Verdict {
        guard !target.isSecure else { return .refuse(reason: "Protected control", check: "secure-field") }
        return StepRisk.verdict(for: step, target: target, ownPID: getpid(), markedByModel: false,
            formChangedThisTask: changed, heldShortcuts: [], pointedPID: target.appPID,
            approvedWebFields: [], approvedPages: [])
    }
}
