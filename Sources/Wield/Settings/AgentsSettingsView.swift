import SwiftUI
import WieldCore

struct AgentsSettingsView: View {
    @Bindable var model: AgentsModel
    private var name: String { model.customName }

    private var custom: [MCPPolicy.Agent] {
        model.agents.filter { AgentClient(rawValue: $0.id)?.automatic != true && $0.id != AgentClient.cursor.rawValue }
    }

    var body: some View {
        Form {
            Section {
                if let notice = model.notice { Text(notice).foregroundStyle(.secondary) }
                ForEach(AgentClient.allCases.filter { $0 != .custom }, id: \.self) { client in
                    row(client, id: client.rawValue)
                }
                ForEach(custom, id: \.tokenHash) { agent in row(.custom, id: agent.id) }
            } header: {
                Text("Connections send your questions to AI. Agents can request access to Mac apps.")
                    .font(.callout).fontWeight(.regular).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                HStack {
                    Text("Agent name")
                    Spacer()
                    TextField("Agent name", text: $model.customName, prompt: Text("e.g. my-agent"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: 264)
                }
                if validName { row(.custom, id: name) }
            } header: {
                Text("Custom MCP agent")
            } footer: {
                Text("Enter a name, then choose Manual setup. Use a unique name with 1–64 letters (A–Z), digits, dots, hyphens or underscores.")
                    .settingsFooter
            }
        }
        .formStyle(.grouped)
        .onAppear { model.discover() }
        .task { await model.findApps() }
        .onChange(of: model.agents) {
            if model.agents.contains(where: { $0.id == name }) { model.customName = "" }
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

    private var canInstall: Bool { model.installed.contains(client) && client.automatic }

    var body: some View {
        DisclosureGroup(isExpanded: expanded) {
            TimelineView(.explicit([Date.now] + (original?.expiresAt.map { [Date(timeIntervalSince1970: $0)] } ?? []))) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    if original?.expired == true {
                        Text("Expired. Disconnect and set up again to restore access.")
                    } else {
                        controls
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
                .padding(.leading, 17)
                .background(RevealAgentControls())
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(client == .custom ? draft.id : client.title).fontWeight(.medium)
                        .fixedSize(horizontal: false, vertical: true)
                    let scope = original ?? draft
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        let count = scope.apps.count
                        Text(scope.expired ? "Expired · No access" :
                            "\(scope.readOnly ? "Read-only" : "Write access") · \(count) \(count == 1 ? "app" : "apps") allowed")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                actions.fixedSize()
            }
            .padding(.leading, 6)
        }
        .onChange(of: original) {
            if let original { draft = original }
            duration = -1
        }
    }

    @ViewBuilder private var actions: some View {
        if let original {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let status = model.status(original, now: context.date)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(status).font(.caption).foregroundStyle(.secondary)
                    HStack {
                        if status == "Needs attention", !original.expired {
                            Button("Retry") { model.retry(original) }.help("Check connection")
                        }
                        Button("Disconnect", role: .destructive) { model.disconnect(client, agent: original) }
                    }
                }
            }
        } else if canInstall {
            Button("Connect") { connect(manual: false) }
        } else {
            HStack {
                if client != .custom && !model.installed.contains(client) {
                    Text("Not installed").font(.caption).foregroundStyle(.secondary)
                }
                Button("Manual setup") { expanded.wrappedValue = true }
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if let expiry = original?.expiresAt {
            Text("Expires \(Date(timeIntervalSince1970: expiry).formatted())")
        }
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Allow write access", isOn: Binding(get: { !draft.readOnly }, set: { draft.readOnly = !$0 }))
            Text("Sensitive steps require a physical click each time. One click can approve up to 10 ordinary steps in the same window for 5 minutes.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        VStack(alignment: .leading, spacing: 4) {
            Menu("Allow app…") {
                ForEach(model.applicationIDs, id: \.self) { id in
                    Button(model.applications[id] ?? id) { draft.apps.insert(id) }.disabled(draft.apps.contains(id))
                }
            }
            .fixedSize()
            Text("Sensitive apps are unavailable. With no apps allowed, the agent can’t see your screen.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(draft.apps.sorted(), id: \.self) { id in
            HStack {
                Text(model.applications[id] ?? id)
                Spacer()
                Button("Remove") { draft.apps.remove(id) }
            }
        }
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

// A grouped Form on macOS does not expose its disclosure content to ScrollViewReader.
private struct RevealAgentControls: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            view.scrollToVisible(view.bounds.insetBy(dx: 0, dy: -12))
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
