import SwiftUI
import WieldCore

struct AgentsSettingsView: View {
    let model: AgentsModel
    @State private var name = ""

    private var custom: [MCPPolicy.Agent] {
        model.agents.filter { AgentClient(rawValue: $0.id)?.automatic != true && $0.id != AgentClient.cursor.rawValue }
    }

    var body: some View {
        Form {
            Section {
                Text("Connections send your questions to AI. Agents can request access to Mac apps.")
                if let notice = model.notice { Text(notice).foregroundStyle(.secondary) }
            }
            Section {
                ForEach(AgentClient.allCases.filter { $0 != .custom }, id: \.self) { client in
                    row(client, id: client.rawValue)
                }
                ForEach(custom, id: \.tokenHash) { agent in row(.custom, id: agent.id) }
            }
            Section("Custom MCP agent") {
                TextField("Agent name", text: $name)
                if validName {
                    row(.custom, id: name)
                } else {
                    Text("Use a unique name with 1–64 letters (A–Z), digits, dots, hyphens or underscores.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { model.discover() }
        .onChange(of: model.agents) {
            if model.agents.contains(where: { $0.id == name }) { name = "" }
        }
    }

    private var validName: Bool {
        !name.isEmpty && name.utf8.count <= 64 && AgentClient(rawValue: name) == nil &&
            name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) } &&
            !model.agents.contains { $0.id == name }
    }

    private func row(_ client: AgentClient, id: String) -> some View {
        let existing = model.agents.first { $0.id == id }
        let agent = existing ?? MCPPolicy.Agent(id: id, tokenHash: "")
        return AgentRow(model: model, client: client, original: existing, draft: agent)
            .id(id + ":" + agent.tokenHash)
            .disabled(!model.loaded)
    }
}

private struct AgentRow: View {
    let model: AgentsModel
    let client: AgentClient
    let original: MCPPolicy.Agent?
    @State var draft: MCPPolicy.Agent
    private var expanded: Binding<Bool> {
        Binding(get: { model.expandedID == draft.id }, set: { model.expandedID = $0 ? draft.id : nil })
    }
    @State private var duration = -1
    @State private var checkingSince = Date.now

    private var canInstall: Bool { model.installed.contains(client) && client.automatic }

    var body: some View {
        DisclosureGroup(isExpanded: expanded) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                if original?.expired == true {
                    Text("Expired. Disconnect and set up again to restore access.")
                } else {
                    controls
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(client == .custom ? draft.id : client.title).fontWeight(.medium)
                    let scope = original ?? draft
                    let count = scope.apps.count
                    Text("\(scope.readOnly ? "Read-only" : "Write access") · \(count) \(count == 1 ? "app" : "apps") allowed")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let original {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(status(original)).font(.caption)
                    }
                    Button("Disconnect", role: .destructive) { model.disconnect(client, agent: original) }
                } else if canInstall {
                    Button("Connect") { connect(manual: false) }
                } else {
                    if client != .custom && !model.installed.contains(client) { Text("Not installed").font(.caption) }
                    Button("Manual setup") { expanded.wrappedValue = true }
                }
            }
        }
        .onChange(of: expanded.wrappedValue, initial: true) { if expanded.wrappedValue { model.findApps() } }
        .onChange(of: original) {
            if let original { draft = original }
            duration = -1
            checkingSince = .now
        }
    }

    private func status(_ agent: MCPPolicy.Agent) -> String {
        if agent.expired { return "Needs attention" }
        if MCPBridge.connected(agent) { return "Connected" }
        return Date.now.timeIntervalSince(checkingSince) < 60 ? "Restart required" : "Needs attention"
    }

    @ViewBuilder private var controls: some View {
        if let expiry = original?.expiresAt {
            Text("Expires \(Date(timeIntervalSince1970: expiry).formatted())")
        }
        Toggle("Allow write access", isOn: Binding(get: { !draft.readOnly }, set: { draft.readOnly = !$0 }))
        Text("Sensitive steps require a physical click each time. One click can approve up to 10 ordinary steps in the same window for 5 minutes.")
            .font(.caption).foregroundStyle(.secondary)
        Menu("Allow app…") {
            ForEach(model.applications.keys.sorted { model.applications[$0, default: ""] < model.applications[$1, default: ""] },
                    id: \.self) { id in
                Button(model.applications[id] ?? id) { draft.apps.insert(id) }.disabled(draft.apps.contains(id))
            }
        }
        ForEach(draft.apps.sorted(), id: \.self) { id in
            HStack {
                Text(model.applications[id] ?? id)
                Spacer()
                Button("Remove") { draft.apps.remove(id) }
            }
        }
        Text("Sensitive apps are unavailable. With no apps allowed, the agent can’t see your screen.")
            .font(.caption).foregroundStyle(.secondary)
        Picker("Access expires", selection: $duration) {
            Text(original?.expiresAt == nil ? "Never" : "Keep current expiry").tag(-1)
            if original?.expiresAt != nil { Text("Never").tag(0) }
            Text("In 1 hour").tag(3600)
            Text("In 1 day").tag(86400)
            Text("In 7 days").tag(604800)
        }
        Stepper("Max steps per task: \(draft.maxSteps)", value: $draft.maxSteps, in: 1...100)
        if let original {
            HStack {
                Button("Save access") { model.update(original, to: policy) }
                    .disabled(original == draft && duration < 0)
                Button("Copy config snippet") { model.copy(client, agent: original) }
                if status(original) == "Needs attention" {
                    Button("Retry") { model.discover(); checkingSince = .now }
                }
            }
        } else {
            Text("Install your client, create the agent, then copy the snippet into \(client.config.map { "~/" + $0 } ?? "its MCP settings").")
                .font(.caption)
            Button("Create for manual setup") { connect(manual: true) }
        }
    }

    private var policy: MCPPolicy.Agent {
        var value = draft
        if duration >= 0 {
            value.expiresAt = duration == 0 ? nil : Date.now.timeIntervalSince1970 + Double(duration)
        }
        return value
    }

    private func connect(manual: Bool) {
        model.connect(client, draft: policy, manual: manual)
    }
}
