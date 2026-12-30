import AppKit
import WieldCore

struct MCPMenuSelection {
    let reader: ClosedMenuReader
    let matches: [ClosedMenuReader.Entry]

    @MainActor static func resolve(_ call: MCPCall, reader: ElementReader, view: MCPWindow) async -> Self? {
        let menus = ClosedMenuReader(reader: reader)
        for _ in 0..<10 {
            guard await reader.stillFront(view),
                  let snapshot = await menus.scan(pid: view.capture.pid, menuVersion: 1) else { return nil }
            guard snapshot.complete else { continue }
            if let path = call.arguments["path"] as? String {
                let parts = path.components(separatedBy: ">").map { $0.trimmingCharacters(in: .whitespaces) }
                return Self(reader: menus, matches: snapshot.entries.filter { $0.path == parts })
            }
            // A partial list cannot establish that a query has a unique match.
            guard !snapshot.truncated, let query = call.arguments["query"] as? String else { return nil }
            let needle = query.trimmingCharacters(in: .whitespaces)
            let matches = snapshot.entries.filter {
                $0.command.title.localizedCaseInsensitiveContains(needle)
                    || $0.command.shortcut?.caseInsensitiveCompare(needle) == .orderedSame
            }
            return Self(reader: menus, matches: matches)
        }
        return nil
    }

    var ambiguity: String {
        let paths = matches.prefix(50).map { $0.path.joined(separator: " > ") }
        return "Ambiguous menu command. " + MCPProtocol.fenced(["paths": paths, "count": matches.count])
    }
}

extension MCPToolExecutor {
    func menu(_ call: MCPCall, view: MCPWindow, batch: Bool) async -> MCPResult {
        func stop(_ reason: String) -> MCPResult { denied(call, reason, bundle: view.bundle) }
        guard let selection = await MCPMenuSelection.resolve(call, reader: reader, view: view),
              let entry = selection.matches.first else { return stop("Menu item unavailable") }
        guard selection.matches.count == 1 else { return stop(selection.ambiguity) }
        let pid = view.capture.pid
        let desc = StepTarget(appPID: pid, appName: view.capture.context.appName, bundleIdentifier: view.bundle,
                              kind: .menuButton, label: entry.command.title, isSecure: false, takesText: false,
                              frame: view.bounds, place: .native)
        let path = entry.path.joined(separator: " > ")
        guard case let .ask(reason, _) = StepRisk.menuApproval(path: entry.path, bundle: view.bundle, target: desc),
              path.utf8.count <= 110, !entry.path.contains(where: { $0.contains(">") }) else {
            return stop("Menu item unavailable")
        }
        guard !batch else { return stop("Batch stopped before a step requiring approval") }
        grant = nil
        guard await ask(view, action: "Menu • \(path)\n\(reason)", session: false) else {
            return stop("Physical approval required")
        }
        guard let fresh = await MCPMenuSelection.resolve(call, reader: reader, view: view),
              fresh.matches == [entry], await reader.stillFront(view), front?.processIdentifier == pid else {
            return stop("Target changed during approval")
        }
        let deadline = budget.deadline(agent)
        guard authorized(), !budget.expired(agent, now: Self.now) else { return stop("Authorization expired") }
        do {
            try audit.append(agent: agent.id, bundle: view.bundle, kind: .menu, control: nil, verdict: .asked)
        } catch { return MCPResult("Audit unavailable", failed: true) }
        paused = false
        let live = authorized
        let work = Task { @MainActor in
            await fresh.reader.pressMCPItem(entry, view: view) { live() && Self.now < deadline }
        }
        return await finish(work, call: call, view: view, changesForm: true)
    }
}
