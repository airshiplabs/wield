import AppKit
import WieldCore

@MainActor final class MCPToolExecutor {
    private static var owners = MCPPolicy.Owners()
    private let agent: MCPPolicy.Agent
    private let reader: ElementReader
    private let audit: MCPAuditLog
    private let authorized: @Sendable () -> Bool
    private let watcher = InputWatcher()
    private var view: MCPWindow?
    private var grant: MCPPolicy.Grant?
    private var changed = false
    private var paused = false
    private var running: Task<Bool, Never>?

    private func pause() {
        paused = true
        grant = nil
        running?.cancel()
    }

    private func watch() {
        watcher.start(onInput: { [weak self] _ in self?.pause() },
                      onKeysHidden: { [weak self] hidden in if hidden { self?.pause() } })
    }
    nonisolated private static var now: TimeInterval { Date.now.timeIntervalSince1970 }
    private var budget = MCPPolicy.TaskBudget(start: MCPToolExecutor.now)
    #if WIELD_TEST_HOOKS
    private let directory: URL
    #endif

    init(agent: MCPPolicy.Agent, reader: ElementReader, directory: URL, authorized: @escaping @Sendable () -> Bool) {
        self.agent = agent
        self.reader = reader
        self.authorized = authorized
        audit = MCPAuditLog(path: directory.appendingPathComponent("audit.jsonl").path)
        #if WIELD_TEST_HOOKS
        self.directory = directory
        #endif
    }

    private var front: NSRunningApplication? {
        #if WIELD_TEST_HOOKS
        if let pid = Headless.fixturePID {
            if FileManager.default.fileExists(atPath: directory.appendingPathComponent("switch").path) { return nil }
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.bundleIdentifier == "com.airshiplabs.wield.fixture" else { return nil }
            return app
        }
        #endif
        return NSWorkspace.shared.frontmostApplication
    }

    private func denied(_ call: MCPCall, _ reason: String, bundle: String) -> MCPResult {
        if call.tool == .look { invalidate() }
        do {
            try audit.append(agent: agent.id, bundle: bundle, kind: call.tool,
                             control: call.arguments["id"] as? Int, verdict: .denied)
        } catch { return MCPResult("Audit unavailable", failed: true) }
        return MCPResult(reason, failed: true)
    }

    func execute(_ call: MCPCall) async -> MCPResult {
        guard let app = front, let bundle = app.bundleIdentifier, let name = app.localizedName, !name.isEmpty,
              app.processIdentifier != getpid() else {
            invalidate()
            return denied(call, "No front app", bundle: "-")
        }
        if view?.capture.pid != app.processIdentifier || view?.bundle != bundle { invalidate() }
        if let reason = agent.denial(bundle: bundle, name: name, writing: call.tool != .look) {
            return denied(call, reason, bundle: bundle)
        }
        guard (call.arguments["app"] as? String ?? bundle) == bundle else {
            return denied(call, "App changed", bundle: bundle)
        }
        guard Self.owners.acquire(bundle) else {
            return denied(call, "busy: app=\(bundle)", bundle: bundle)
        }
        defer { Self.owners.release(bundle); watcher.stop() }
        #if WIELD_TEST_HOOKS
        if Headless.isOn && call.tool == .look { await holdForVerification("hold-look") }
        #endif
        if call.tool == .look { return await look(call, pid: app.processIdentifier, bundle: bundle) }
        guard let view, view.bundle == bundle, view.capture.pid == app.processIdentifier,
              await reader.stillFront(view) else {
            invalidate()
            return denied(call, "Window changed or look required", bundle: bundle)
        }
        let batch = call.tool == .batch
        #if WIELD_TEST_HOOKS
        // Consume one explicit fixture approval. Reads never create or renew a grant.
        if batch, grant == nil, !paused, !agent.readOnly, Headless.fixturePID == view.capture.pid,
           unlink(directory.appendingPathComponent("allow-session").path) == 0 {
            grant = MCPPolicy.Grant(pid: view.capture.pid, start: Self.now)
        }
        #endif
        if batch && (grant == nil || paused) { return denied(call, "Session approval required", bundle: bundle) }
        if batch { watch() }
        let calls = batch ? call.steps : [call]
        var results = [String]()
        for item in calls {
            guard self.view != nil else {
                let error = denied(item, "App or window changed", bundle: bundle)
                return MCPResult((results + [error.text]).joined(separator: "\n"), failed: true)
            }
            #if WIELD_TEST_HOOKS
            if !results.isEmpty && Headless.isOn {
                await holdForVerification("hold")
                if FileManager.default.fileExists(atPath: directory.appendingPathComponent("input").path) { pause() }
            }
            #endif
            if front?.processIdentifier != view.capture.pid ||
                (item.arguments["app"] as? String ?? bundle) != bundle {
                invalidate()
                let error = denied(item, "App changed", bundle: bundle)
                return MCPResult((results + [error.text]).joined(separator: "\n"), failed: true)
            }
            let answer = await perform(item, view: view, batch: batch)
            results.append(answer.text)
            if answer.failed {
                invalidate()
                return MCPResult(results.joined(separator: "\n"), failed: true)
            }
        }
        if batch && call.arguments["look_after"] as? Bool == true,
           let followUp = MCPCall(name: "look", arguments: [:]) {
            guard self.view != nil else {
                return MCPResult((results + ["App or window changed"]).joined(separator: "\n"), failed: true)
            }
            let after = await look(followUp, pid: app.processIdentifier, bundle: bundle)
            results.append(after.text)
            return MCPResult(results.joined(separator: "\n"), failed: after.failed)
        }
        return MCPResult(results.joined(separator: "\n"))
    }

    #if WIELD_TEST_HOOKS
    private func holdForVerification(_ name: String) async {
        let path = directory.appendingPathComponent(name).path
        guard FileManager.default.fileExists(atPath: path) else { return }
        FileManager.default.createFile(atPath: path + ".started", contents: nil)
        let deadline = ContinuousClock.now + .seconds(5)
        while FileManager.default.fileExists(atPath: path), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
    #endif

    private func invalidate() {
        grant = nil
        view = nil
    }

    private func look(_ call: MCPCall, pid: pid_t, bundle: String) async -> MCPResult {
        if let reason = budget.consume(agent, now: Self.now) { return denied(call, reason, bundle: bundle) }
        guard authorized(), let window = await reader.mcpWindow(pid: pid, bundle: bundle,
            title: call.arguments["window"] as? String, limit: call.arguments["max_elements"] as? Int ?? 250),
            authorized(), !budget.expired(agent, now: Self.now) else {
            return denied(call, "Window unavailable", bundle: bundle)
        }
        if let previous = view, grant != nil {
            let same = await reader.sameWindow(previous, window)
            if paused || !same { grant = nil }
        }
        do {
            try audit.append(agent: agent.id, bundle: bundle, kind: .look, control: nil, verdict: .auto)
        } catch {
            invalidate()
            return MCPResult("Audit unavailable", failed: true)
        }
        view = window
        let elements: [[String: Any]] = window.controls.map {
            ["id": $0.id, "kind": $0.kind.rawValue, "label": $0.label ?? "", "isSecure": $0.isSecure,
             "registered": window.capture.context.actions.canTarget(control: $0.id)]
        }
        let b = window.bounds
        return MCPResult(MCPProtocol.fenced(["app": bundle, "window": window.capture.context.windowTitle ?? "",
            "bounds": [b.minX, b.minY, b.width, b.height], "elements": elements, "truncated": window.cut]))
    }

    private struct Plan {
        let step: ActionStep
        let mutation: ElementReader.Mutation?
        let control: Int?
    }

    private func plan(_ call: MCPCall, view: MCPWindow) -> Plan? {
        let args = call.arguments
        var id = args["id"] as? Int
        if let label = args["label"] as? String {
            let matches = view.controls.filter { $0.label == label }
            guard matches.count == 1 else { return nil }
            id = matches[0].id
        }
        if let id, !view.capture.context.actions.canTarget(control: id) { return nil }
        switch call.tool {
        case .click:
            guard let id else { return nil }
            return Plan(step: .press(control: id), mutation: .click, control: id)
        case .select:
            guard let id, let option = args["option"] as? String else { return nil }
            return Plan(step: .press(control: id), mutation: .select(option), control: id)
        case .type:
            guard let text = args["text"] as? String else { return nil }
            return Plan(step: .type(text: text, control: id),
                        mutation: .type(text, replace: args["replace"] as? Bool == true,
                                        submit: args["submit"] as? Bool == true), control: id)
        case .press:
            guard let raw = args["key"] as? String, let key = ActionKey(rawValue: raw == "enter" ? "return" : raw)
            else { return nil }
            let mods = (args["modifiers"] as? [String] ?? []).compactMap(ActionKey.Modifier.init(rawValue:))
            return Plan(step: .key(key, modifiers: Set(mods)), mutation: nil, control: nil)
        case .scroll:
            guard let lines = args["lines"] as? Int else { return nil }
            let point = CGPoint(x: (args["x"] as? Int).map { CGFloat($0) } ?? view.bounds.midX,
                                y: (args["y"] as? Int).map { CGFloat($0) } ?? view.bounds.midY)
            guard view.bounds.contains(point) else { return nil }
            return Plan(step: .scroll(at: point, lines: args["direction"] as? String == "up" ? -lines : lines),
                        mutation: nil, control: nil)
        default: return nil
        }
    }

    private func perform(_ call: MCPCall, view: MCPWindow, batch: Bool) async -> MCPResult {
        func stop(_ message: String) -> MCPResult { denied(call, message, bundle: view.bundle) }
        if let reason = budget.consume(agent, now: Self.now) { return stop(reason) }
        if batch && paused { return stop("Paused by user input") }
        guard let plan = plan(call, view: view), await reader.stillFront(view),
              let target = await reader.readTarget(for: plan.step, in: view.capture),
              !target.description.isSecure, target.description.place != .unread else { return stop("Target unavailable") }

        let desc = target.description
        let submit = plan.mutation?.submits == true
        var decisions = [MCPPolicy.judge(plan.step, target: desc, changed: changed)]
        var action = "\(call.tool.rawValue) • \(TextFlattening.snippet(desc.label ?? "focused control", limit: 48))"
        if case let .select(option) = plan.mutation {
            guard desc.kind == .popUpButton else { return stop("Expected a pop-up button") }
            let item = StepTarget(appPID: desc.appPID, appName: desc.appName, bundleIdentifier: desc.bundleIdentifier,
                kind: .popUpButton, label: option, isSecure: false, takesText: false, frame: desc.frame, place: desc.place)
            decisions.append(MCPPolicy.judge(plan.step, target: item, changed: changed))
            action += " → " + TextFlattening.snippet(option, limit: 48)
        }
        if case let .type(text, replace, _) = plan.mutation {
            guard desc.takesText else { return stop("Expected a text field") }
            if replace { decisions.append(MCPPolicy.judge(.replace(text: text), target: desc, changed: changed)) }
            action += replace ? " (replace)" : " (insert)"
            action += " “" + TextFlattening.snippet(text, limit: 80) + "”"
            if submit {
                let key = ActionStep.key(.return, modifiers: [])
                guard await reader.mcpMatches(target, step: key, view: view) else {
                    return stop("Focus required for submit")
                }
                decisions.append(MCPPolicy.judge(key, target: desc, changed: true))
                action += " and press Return"
            }
        }
        if case let .key(key, mods) = plan.step { action = ActionKey.name(key, modifiers: mods) }
        var risky = false
        for decision in decisions {
            switch decision {
            case .refuse(_, let check): return stop(check)
            case .ask(let reason, _):
                risky = true
                action += "\n" + TextFlattening.snippet(reason, limit: 110)
            case .run: break
            }
        }
        let pid = view.capture.pid
        if batch && paused { return stop("Paused by user input") }
        let approved = !risky && !paused && grant?.use(pid: pid, now: Self.now) == true
        if !approved {
            guard !batch else { return stop("Batch stopped before a step requiring approval") }
            grant = nil
            guard Desktop.allowsLiveInput,
                  await MCPApproval().ask(agent: agent.id, app: view.bundle, action: action, session: !risky)
            else { return stop("Physical approval required") }
            paused = false
            if !risky {
                grant = MCPPolicy.Grant(pid: pid, start: Self.now)
                _ = grant?.use(pid: pid, now: Self.now)
            }
        }
        if submit, let reason = budget.consume(agent, now: Self.now) { return stop(reason) }
        guard authorized(), !budget.expired(agent, now: Self.now) else { return stop("Authorization expired") }
        do {
            try audit.append(agent: agent.id, bundle: view.bundle, kind: call.tool, control: plan.control,
                             verdict: approved ? .auto : .asked)
        } catch { return MCPResult("Audit unavailable", failed: true) }

        let work = Task { @MainActor in
            await self.apply(plan, to: target, view: view)
        }
        running = work
        watch()
        let completed = await work.value
        running = nil
        // The audit already contains the decision. Never record a second denial after dispatch.
        if !(await reader.stillFront(view)) { invalidate() }
        if paused { return MCPResult("Paused by user input", failed: true) }
        guard completed else {
            return MCPResult("Step unconfirmed. Check the window before retrying.", failed: true)
        }
        if MCPPolicy.changesForm(plan.step, target: desc) { changed = true }
        return MCPResult("\(call.tool.rawValue): done")
    }

    private func apply(_ plan: Plan, to target: ActTarget, view: MCPWindow) async -> Bool {
        let deadline = min(budget.deadline(agent), grant?.deadline ?? .infinity)
        guard await reader.mcpMatches(target, step: plan.step, view: view), !Task.isCancelled,
              authorized(), Self.now < deadline else { return false }
        if let mutation = plan.mutation {
            let live = authorized
            guard await reader.mutate(mutation, step: plan.step, target: target, view: view, authorized: {
                Self.now < deadline && live()
            })
            else { return false }
            if !mutation.submits { return true }
            let key = ActionStep.key(.return, modifiers: [])
            guard await reader.mcpMatches(target, step: key, view: view), authorized(),
                  !budget.expired(agent, now: Self.now), !Task.isCancelled else { return false }
            do {
                try audit.append(agent: agent.id, bundle: view.bundle, kind: .press, control: plan.control, verdict: .asked)
                return try await InputPoster.press(.return, modifiers: [], into: view.capture.pid) == nil
            } catch { return false }
        }
        do {
            switch plan.step {
            case let .key(key, modifiers):
                return try await InputPoster.press(key, modifiers: modifiers, into: view.capture.pid) == nil
            case let .scroll(point, lines):
                return try await InputPoster.scroll(at: point, lines: lines) == nil
            default: return false
            }
        } catch { return false }
    }
}
