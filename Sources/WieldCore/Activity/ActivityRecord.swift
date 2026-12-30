import Foundation

public enum ActivitySurface: String, Codable, CaseIterable, Sendable {
    case point, voice, mcp
    public var title: String { self == .mcp ? "Agents" : rawValue.capitalized }
}

public enum ActivityActionKind: String, Codable, CaseIterable, Sendable {
    case pointAsk = "point_ask", pointRegion = "point_region", askWithoutPointing = "ask_without_pointing"
    case voiceGuide = "voice_guide", voiceAnnotate = "voice_annotate", voiceWindowLayout = "voice_window_layout"
    case voiceMenu = "voice_menu", voiceSwitchApp = "voice_switch_app", voiceShortcut = "voice_shortcut"
    case voiceScroll = "voice_scroll", voiceAct = "voice_act"
    case mcpLook = "mcp_look", mcpScreenshot = "mcp_screenshot", mcpClick = "mcp_click"
    case mcpClickPoint = "mcp_click_point", mcpMenu = "mcp_menu", mcpType = "mcp_type"
    case mcpSelect = "mcp_select", mcpPress = "mcp_press", mcpScroll = "mcp_scroll", mcpBatch = "mcp_batch"

    public var surface: ActivitySurface {
        switch self {
        case .pointAsk, .pointRegion, .askWithoutPointing: .point
        case .voiceGuide, .voiceAnnotate, .voiceWindowLayout, .voiceMenu, .voiceSwitchApp,
             .voiceShortcut, .voiceScroll, .voiceAct: .voice
        default: .mcp
        }
    }

    public var title: String {
        switch self {
        case .pointAsk: "Point & Ask"
        case .pointRegion: "Ask about a region"
        case .askWithoutPointing: "Ask Without Pointing"
        case .voiceGuide: "Guide"
        case .voiceAnnotate: "Annotate"
        case .voiceWindowLayout: "Window layout"
        case .voiceMenu, .mcpMenu: "Menu"
        case .voiceSwitchApp: "Switch app"
        case .voiceShortcut: "Shortcut"
        case .voiceScroll, .mcpScroll: "Scroll"
        case .voiceAct: "Act"
        case .mcpLook: "Inspect window"
        case .mcpScreenshot: "Screenshot"
        case .mcpClick: "Click"
        case .mcpClickPoint: "Click point"
        case .mcpType: "Type"
        case .mcpSelect: "Select"
        case .mcpPress: "Press"
        case .mcpBatch: "Batch"
        }
    }
}

public enum ActivityVerdict: String, Codable, CaseIterable, Sendable {
    case auto, asked, denied, notApplicable = "not_applicable"
    public var title: String {
        switch self {
        case .auto: "Automatic"
        case .asked: "Approval required"
        case .denied: "Denied"
        case .notApplicable: "Not applicable"
        }
    }
}

public enum ActivityOutcome: String, Codable, CaseIterable, Sendable {
    case completed, denied, cancelled, failed, paused
    public var title: String { rawValue.capitalized }
}

/// Only this validated, immutable projection leaves the store. No input or execution payload.
public struct ActivityRecord: Identifiable, Sendable, Encodable, Equatable {
    public let schemaVersion = 1
    public let id: UUID
    public let timestamp: Date
    public let surface: ActivitySurface
    public let actionKind: ActivityActionKind
    public let verdict: ActivityVerdict
    public let outcome: ActivityOutcome
    public let bundleID: String?
    public let appName: String?
    public let agentID: String?
    public let controlID: Int?
    public var canReplay: Bool { false }

    public init?(_ kind: ActivityActionKind, target: ActivityTarget?, verdict: ActivityVerdict,
                 outcome: ActivityOutcome, agentID: String? = nil, controlID: Int? = nil,
                 id: UUID = UUID(), timestamp: Date = .now, now: Date = .now) {
        guard timestamp.timeIntervalSince1970.isFinite, timestamp <= now.addingTimeInterval(300),
              (kind == .askWithoutPointing) == (target == nil) else { return nil }
        if kind.surface == .mcp {
            guard let agentID, (1...64).contains(agentID.utf8.count),
                  agentID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }),
                  !ActivityRedactor.containsSecretPattern(agentID),
                  controlID.map({ (1...250).contains($0) }) ?? true else { return nil }
        } else if agentID != nil || controlID != nil { return nil }
        self.id = id
        self.timestamp = timestamp
        surface = kind.surface
        actionKind = kind
        self.verdict = verdict
        self.outcome = outcome
        bundleID = target?.bundleID
        appName = target?.appName
        self.agentID = agentID
        self.controlID = controlID
    }

    private static let keys: Set<String> = [
        "schemaVersion", "id", "timestamp", "surface", "actionKind", "verdict", "outcome",
        "bundleID", "appName", "agentID", "controlID",
    ]
    private static let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    func line() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var field = encoder.singleValueContainer()
            try field.encode(Self.format.format(date))
        }
        let data = try encoder.encode(self) + [10]
        guard data.count <= ActivityStore.maxLineBytes else { throw MCPPrivateFile.Failure.unsafe }
        return data
    }

    static func decode(_ data: Data, now: Date) -> Self? {
        guard data.count < ActivityStore.maxLineBytes,
              let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              keys.isSuperset(of: fields.keys), fields["schemaVersion"] as? Int == 1,
              (fields["schemaVersion"] as? NSNumber).map({ CFGetTypeID($0) != CFBooleanGetTypeID() }) == true,
              let id = (fields["id"] as? String).flatMap(UUID.init(uuidString:)),
              let date = fields["timestamp"] as? String, date.hasSuffix("Z"),
              let timestamp = try? format.parse(date),
              let kind = (fields["actionKind"] as? String).flatMap(ActivityActionKind.init(rawValue:)),
              fields["surface"] as? String == kind.surface.rawValue,
              let verdict = (fields["verdict"] as? String).flatMap(ActivityVerdict.init(rawValue:)),
              let outcome = (fields["outcome"] as? String).flatMap(ActivityOutcome.init(rawValue:)),
              ["agentID", "bundleID", "appName"].allSatisfy({ fields[$0] == nil || fields[$0] is String }),
              fields["controlID"] == nil || (fields["controlID"] as? NSNumber).map({
                  CFGetTypeID($0) != CFBooleanGetTypeID() && $0 is Int
              }) == true else { return nil }
        let target = ActivityTarget(bundleID: fields["bundleID"] as? String, name: fields["appName"] as? String)
        guard target?.appName == fields["appName"] as? String,
              target?.bundleID == fields["bundleID"] as? String else { return nil }
        return Self(kind, target: target, verdict: verdict, outcome: outcome, agentID: fields["agentID"] as? String,
                    controlID: fields["controlID"] as? Int, id: id, timestamp: timestamp, now: now)
    }

    public var summary: String {
        [surface.title, appName, agentID, outcome.title].compactMap { $0 }.joined(separator: " · ")
    }

    public var details: String {
        let target = controlID.map { "control #\($0)" }
        let fields: [(String, String?)] = [
            ("Source", surface.title), ("Action", actionKind.title), ("App", appName),
            ("Agent", agentID), ("Target", target), ("Approval", verdict.title),
            ("Result", outcome.title), ("Time", ActivitySanitizer.clean(timestamp.formatted(date: .long, time: .standard))),
            ("ID", id.uuidString),
        ]
        return fields.compactMap { label, value in value.map { "\(label): \($0)" } }.joined(separator: "\n")
    }

    public func matches(query: String, source: ActivitySurface?, app: String?, result: ActivityOutcome?) -> Bool {
        guard source == nil || source == surface, app == nil || app == appName,
              result == nil || result == outcome else { return false }
        return query.isEmpty || [summary, actionKind.title, verdict.title, controlID.map { "control #\($0)" } ?? ""]
            .contains { $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive, .literal]) != nil }
    }
}
