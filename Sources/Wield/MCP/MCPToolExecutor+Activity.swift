import WieldCore

extension MCPCall {
    func safeForHistory(in controls: [PointControl]?) -> Bool {
        if let label = arguments["label"] as? String {
            // Secure labels are suppressed. An unresolved label cannot establish safety.
            guard let controls else { return false }
            let matches = controls.filter { $0.label == label }
            guard !matches.isEmpty, !matches.contains(where: \.isSecure) else { return false }
        }
        if let id = arguments["id"] as? Int, (1...250).contains(id) {
            return controls?.first(where: { $0.id == id })?.isSecure == false
        }
        return true
    }
}

/// Never accept the call arguments, control labels, audit file, or tool output.
@MainActor final class AgentActivity {
    private var recordedType = false
    private let controller: ActivityController
    private let token: UInt64
    private let target: ActivityTarget
    private let agent: String

    init?(_ controller: ActivityController?, bundle: String, name: String, agent: String) {
        guard let controller, let token = controller.token, bundle != "-",
              let target = ActivityTarget(bundleID: bundle, name: name) else { return nil }
        self.controller = controller
        self.token = token
        self.target = target
        self.agent = agent
    }

    func typedBeforeSubmit(_ verdict: ActivityVerdict, control: Int?) {
        recordedType = true
        finish(.type, verdict, .completed, control: control)
    }

    func dispatched(_ tool: MCPTool, _ verdict: ActivityVerdict, _ outcome: ActivityOutcome, control: Int?) {
        defer { recordedType = false }
        if tool != .type || !recordedType { finish(tool, verdict, outcome, control: control) }
    }

    func finish(_ tool: MCPTool, _ verdict: ActivityVerdict, _ outcome: ActivityOutcome, control: Int? = nil) {
        guard let kind = ActivityActionKind(rawValue: "mcp_" + tool.rawValue) else { return }
        let now = controller.clock()
        let id = control.flatMap { (1...250).contains($0) ? $0 : nil }
        controller.record(ActivityRecord(kind, target: target, verdict: verdict, outcome: outcome,
                                         agentID: agent, controlID: id, timestamp: now, now: now), token: token)
    }
}
