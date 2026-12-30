import AppKit
import WieldCore

@MainActor @Observable final class AgentsModel {
    typealias Agent = MCPPolicy.Agent

    let store: MCPAgentStore
    let patcher: AgentConfigPatcher
    var agents: [Agent] = []
    var installed: Set<AgentClient> = []
    var applications: [String: String] = [:]
    var expandedID: String?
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

    func findApps() {
        guard Desktop.allowsLiveInput else { return }
        var choices: [String: String] = [:]
        func add(_ id: String?, _ name: String?) {
            guard let id, let name, id != Bundle.main.bundleIdentifier,
                  !SensitiveApps.contains(bundleIdentifier: id, name: name) else { return }
            choices[id] = name
        }
        let files = FileManager.default
        let folders = files.urls(for: .applicationDirectory, in: [.systemDomainMask, .localDomainMask, .userDomainMask])
        for folder in folders {
            let urls = try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            for url in urls ?? [] where url.pathExtension == "app" {
                add(Bundle(url: url)?.bundleIdentifier, url.deletingPathExtension().lastPathComponent)
            }
        }
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            add(app.bundleIdentifier, app.localizedName)
        }
        applications = choices
    }

    func connect(_ client: AgentClient, draft: Agent, manual: Bool) {
        guard loaded, !agents.contains(where: { $0.id == draft.id }) else { return }
        do {
            let (agent, token) = try store.issue(id: draft.id, readOnly: draft.readOnly, apps: draft.apps,
                                                 expiresAt: draft.expiresAt, maxSteps: draft.maxSteps)
            agents.append(agent)
            do {
                try patcher.install(client, token: token, manual: manual)
                if manual { expandedID = agent.id }
                notice = manual ? "Copy the snippet into your client’s MCP settings, then restart it." :
                    "Restart \(client.title) to connect."
            } catch {
                try store.revoke(agent)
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
        agents.removeAll { $0 == agent }
        do {
            try patcher.remove(client, hash: agent.tokenHash)
            notice = "Access revoked. Remove any manual entry from your client."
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
