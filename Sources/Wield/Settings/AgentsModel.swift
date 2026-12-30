import AppKit
import WieldCore

@MainActor @Observable final class AgentsModel {
    typealias Agent = MCPPolicy.Agent

    let store: MCPAgentStore
    let patcher: AgentConfigPatcher
    var agents: [Agent] = []
    var installed: Set<AgentClient> = []
    var applications: [String: String] = [:]
    var applicationIDs: [String] = []
    private var restartUntil: [String: Date] = [:]
    var expandedID: String?
    var customName = ""
    var notice: String?
    var loaded = false

    static func current() -> AgentsModel? {
        guard let directory = MCPBridge.directory, let executable = Bundle.main.executableURL else { return nil }
        #if WIELD_TEST_HOOKS
        guard let home = Profile.verifyDirectory else { return nil }
        #else
        let home = FileManager.default.homeDirectoryForCurrentUser
        #endif
        return AgentsModel(directory: directory, home: home, executable: executable)
    }

    init(directory: URL, home: URL, executable: URL) {
        store = MCPAgentStore(directory: directory)
        patcher = AgentConfigPatcher(home: home, executable: executable.path)
    }

    func discover() {
        installed = Set(AgentClient.allCases.filter { $0.installed(home: patcher.home) })
        do {
            agents = try store.list()
            loaded = true
        } catch {
            loaded = false
            notice = "Can’t read agents.json. Check the file and its permissions."
        }
    }

    nonisolated static func appNames(at url: URL) -> [(String?, String?)] {
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return [] }
        var names = [FileManager.default.displayName(atPath: url.path)]
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            if let name = bundle.infoDictionary?[key] as? String { names.append(name) }
            if let name = bundle.localizedInfoDictionary?[key] as? String { names.append(name) }
            if let name = bundle.object(forInfoDictionaryKey: key) as? String { names.append(name) }
        }
        // Keep the filename as the picker label after checking every alias.
        names.append(url.deletingPathExtension().lastPathComponent)
        return names.map { (id, $0) }
    }

    func findApps() async {
        guard Desktop.allowsLiveInput else { return }
        let installed = await Task.detached(priority: .utility) {
            var apps: [(String?, String?)] = []
            let files = FileManager.default
            let folders = files.urls(for: .applicationDirectory, in: [.systemDomainMask, .localDomainMask, .userDomainMask])
            for folder in folders {
                let urls = try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                for url in urls ?? [] where url.pathExtension == "app" {
                    apps.append(contentsOf: AgentsModel.appNames(at: url))
                }
            }
            return apps
        }.value
        guard !Task.isCancelled else { return }
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        setApps(installed + running.map { ($0.bundleIdentifier, $0.localizedName) })
    }

    func setApps(_ candidates: [(String?, String?)]) {
        var choices: [String: String] = [:]
        var blocked = Set<String>()
        for (id, name) in candidates {
            guard let id, let name, id != Bundle.main.bundleIdentifier else { continue }
            if SensitiveApps.contains(bundleIdentifier: id, name: name) { blocked.insert(id) }
            else { choices[id] = name }
        }
        for id in blocked { choices[id] = nil }
        applications = choices
        applicationIDs = choices.keys.sorted { choices[$0, default: ""] < choices[$1, default: ""] }
    }

    func status(_ agent: Agent, now: Date) -> String {
        if agent.expired { return "Needs attention" }
        if MCPBridge.connected(agent) { return "Connected" }
        if let deadline = restartUntil[agent.tokenHash], now < deadline { return "Restart required" }
        return "Needs attention"
    }

    func retry(_ agent: Agent) {
        discover()
        guard loaded, agents.contains(agent) else { return }
        notice = MCPBridge.connected(agent) ? "Connected." : "Check connection. Restart your client and retry."
    }

    func connect(_ client: AgentClient, draft: Agent, manual: Bool) {
        guard loaded, !agents.contains(where: { $0.id == draft.id }) else { return }
        do {
            let (agent, token) = try store.issue(id: draft.id, readOnly: draft.readOnly, apps: draft.apps,
                                                 expiresAt: draft.expiresAt, maxSteps: draft.maxSteps)
            agents.append(agent)
            do {
                try patcher.install(client, token: token, manual: manual)
                restartUntil[agent.tokenHash] = .now.addingTimeInterval(60)
                if manual { expandedID = agent.id }
                notice = manual ? "Copy the snippet into your client’s MCP settings, then restart it." :
                    "Restart \(client.title) to connect."
            } catch {
                try store.revoke(agent)
                MCPBridge.disconnect(tokenHash: agent.tokenHash)
                agents.removeAll { $0 == agent }
                expandedID = agent.id
                notice = manual ? "Can’t save the private token file." :
                    "Couldn’t register \(client.title). Check its config or choose manual setup."
            }
        } catch {
            notice = "Couldn’t save agent access. Check agents.json and its permissions."
            discover()
        }
    }

    func update(_ original: Agent, to new: Agent) {
        do {
            try store.update(original, to: new)
            MCPBridge.disconnect(tokenHash: original.tokenHash)
            restartUntil[new.tokenHash] = .now.addingTimeInterval(60)
            notice = "Access updated. Restart the client."
        } catch { notice = "Couldn’t change access. Check the agent and try again." }
        discover()
    }

    func disconnect(_ client: AgentClient, agent: Agent) {
        do {
            try store.revoke(agent)
        } catch {
            notice = "Couldn’t revoke access. Check agents.json and try again."
            discover()
            return
        }
        MCPBridge.disconnect(tokenHash: agent.tokenHash)
        restartUntil[agent.tokenHash] = nil
        agents.removeAll { $0 == agent }
        do {
            let cleanup = try patcher.remove(client, hash: agent.tokenHash)
            notice = cleanup == .manual ? "Access revoked. Remove your manual entry from the client." : "Access revoked."
        } catch {
            notice = "Access revoked. Cleanup incomplete. Check the client config and token file."
        }
    }

    func copy(_ client: AgentClient, agent: Agent) {
        guard Desktop.allowsLiveInput else { return }
        do {
            let snippet = try patcher.snippet(client, hash: agent.tokenHash)
            NSPasteboard.general.clearContents()
            notice = NSPasteboard.general.setString(snippet, forType: .string) ?
                "Copied. Merge the entry with your client’s existing settings." : "Couldn’t copy the snippet."
        } catch { notice = "Token file unavailable. Disconnect and set up the agent again." }
    }
}
