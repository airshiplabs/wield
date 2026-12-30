import WieldCore

/// Never accept the call arguments, control labels, audit file, or tool output.
@MainActor struct AgentActivity {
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

    func finish(_ tool: MCPTool, _ verdict: ActivityVerdict, _ outcome: ActivityOutcome, control: Int? = nil) {
        guard let kind = ActivityActionKind(rawValue: "mcp_" + tool.rawValue) else { return }
        controller.record(ActivityRecord(kind, target: target, verdict: verdict, outcome: outcome,
                                         agentID: agent, controlID: control), token: token)
    }
}
