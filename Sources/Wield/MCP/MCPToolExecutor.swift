import AppKit
import WieldCore

@MainActor final class MCPToolExecutor {
    private static var owners = MCPPolicy.Owners()
    let agent: MCPPolicy.Agent
    let reader: ElementReader
    let audit: MCPAuditLog
    let activity: ActivityController?
    private var history: AgentActivity?
    let authorized: @Sendable () -> Bool
    private let watcher = InputWatcher()
    private var view: MCPWindow?
    var grant: MCPPolicy.Grant?
    private var changed = false
    var paused = false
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
    nonisolated static var now: TimeInterval { Date.now.timeIntervalSince1970 }
    private(set) var budget = MCPPolicy.TaskBudget(start: MCPToolExecutor.now)
    #if WIELD_TEST_HOOKS
    let directory: URL
    #endif

    init(agent: MCPPolicy.Agent, reader: ElementReader, directory: URL, activity: ActivityController?,
         authorized: @escaping @Sendable () -> Bool) {
        self.activity = activity
        self.agent = agent
        self.reader = reader
        self.authorized = authorized
        audit = MCPAuditLog(path: directory.appendingPathComponent("audit.jsonl").path)
        #if WIELD_TEST_HOOKS
        self.directory = directory
        #endif
    }

    var front: NSRunningApplication? {
        #if WIELD_TEST_HOOKS
        if let pid = Headless.fixturePID {
            if FileManager.default.fileExists(atPath: directory.appendingPathComponent("switch").path) { return nil }
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.bundleIdentifier == "com.airshiplabs.wield.fixture" else { return nil }
            return app
        }
        guard DesktopRegressionProbe.live else { return nil }
        return DesktopRegressionProbe.front
        #else
        return NSWorkspace.shared.frontmostApplication
        #endif
    }

    func denied(_ call: MCPCall, _ reason: String, bundle: String) -> MCPResult {
        if call.tool == .look { invalidate() }
        do {
            try audit.append(agent: agent.id, bundle: bundle, kind: call.tool,
                             control: call.arguments["id"] as? Int, verdict: .denied)
        } catch { return MCPResult("Audit unavailable", failed: true) }
        if reason != "secure-field", reason != "sensitive-app", call.safeForHistory(in: view?.controls) {
            history?.finish(call.tool, .denied, .denied, control: call.arguments["id"] as? Int)
        }
        return MCPResult(reason, failed: true)
    }

    func execute(_ call: MCPCall) async -> MCPResult {
        guard let app = front, let bundle = app.bundleIdentifier, let name = app.localizedName, !name.isEmpty,
              app.processIdentifier != getpid() else {
            invalidate()
            return denied(call, "No front app", bundle: "-")
        }
        // One request at a time per authenticated connection, including batch children.
        history = AgentActivity(activity, bundle: bundle, name: name, agent: agent.id)
        defer { history = nil }
        if view?.capture.pid != app.processIdentifier || view?.bundle != bundle { invalidate() }
        if let reason = agent.denial(bundle: bundle, name: name, writing: !call.tool.readOnly) {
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
        if call.tool == .screenshot {
            if let reason = budget.consume(agent, now: Self.now) { return denied(call, reason, bundle: bundle) }
            guard screenRecording else { return denied(call, "Screen Recording permission required", bundle: bundle) }
            guard authorized(), let result = await screenshot(view, annotated: call.arguments["annotated"] as? Bool == true),
                  authorized(), !budget.expired(agent, now: Self.now) else {
                return denied(call, "Capture unavailable. Run look again.", bundle: bundle)
            }
            do {
                try audit.append(agent: agent.id, bundle: bundle, kind: .screenshot, control: nil, verdict: .auto)
            } catch { return MCPResult("Audit unavailable", failed: true) }
            history?.finish(.screenshot, .auto, .completed)
            return result
        }
        let batch = call.tool == .batch
        #if WIELD_TEST_HOOKS
        // Consume one explicit fixture approval. Reads never create or renew a grant.
        if batch, grant == nil, !paused, !agent.readOnly, Headless.fixturePID == view.capture.pid,
           unlink(directory.appendingPathComponent("allow-session").path) == 0 {
            grant = MCPPolicy.Grant(window: view.identity, start: Self.now)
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

    func ask(_ view: MCPWindow, action: String, session: Bool) async -> Bool {
        #if WIELD_TEST_HOOKS
        if Headless.fixturePID == view.capture.pid {
            await holdForVerification("hold-approval")
            let path = directory.appendingPathComponent(session ? "allow-ordinary" : "allow-once")
            return unlink(path.path) == 0
        }
        #endif
        return await MCPApproval().ask(agent: agent.id, app: view.bundle, action: action, session: session)
    }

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
        let mode = call.arguments["ocr"] as? String ?? "auto"
        var tokens: [OCRMerge.Token]?
        if mode == "always" || (mode == "auto" && window.needsOCR && screenRecording) {
            guard screenRecording else { return denied(call, "Screen Recording permission required", bundle: bundle) }
            tokens = await recognize(window)
            if mode == "always", tokens == nil { return denied(call, "OCR unavailable", bundle: bundle) }
        }
        guard await reader.stillFront(window), authorized(), !budget.expired(agent, now: Self.now) else {
            return denied(call, "Window unavailable", bundle: bundle)
        }
        if grant != nil {
            let keep = await retainedSession(for: window)
            grant = MCPPolicy.grant(afterLook: grant, keep: keep, captured: window.identity)
        }
        do {
            try audit.append(agent: agent.id, bundle: bundle, kind: .look, control: nil, verdict: .auto)
        } catch {
            invalidate()
            return MCPResult("Audit unavailable", failed: true)
        }
        history?.finish(.look, .auto, .completed)
        view = window
        return window.result(ocr: tokens)
    }

    private func retainedSession(for window: MCPWindow) async -> Bool {
        guard !paused, let previous = view else { return false }
        return await reader.sameWindow(previous, window)
    }

    private func perform(_ call: MCPCall, view: MCPWindow, batch: Bool) async -> MCPResult {
        func stop(_ message: String) -> MCPResult { denied(call, message, bundle: view.bundle) }
        if let reason = budget.consume(agent, now: Self.now) { return stop(reason) }
        if batch && paused { return stop("Paused by user input") }
        if call.tool == .menu { return await menu(call, view: view, batch: batch) }
        let label = call.arguments["label"] as? String
        if let label {
            let ids = view.controls.filter { $0.label == label }.map { String($0.id) }
            if ids.count > 1 { return stop("Ambiguous label. Matching control IDs: " + ids.joined(separator: ", ")) }
        }
        guard let plan = plan(call, view: view), await reader.stillFront(view) else { return stop("Target unavailable") }
        let resolved: ActTarget?
        if case let .click(point) = plan.step {
            resolved = await reader.mcpPoint(point, view: view)
        } else {
            resolved = await reader.readTarget(for: plan.step, in: view.capture)
        }
        guard let target = resolved else { return stop("Target unavailable") }
        guard !target.description.isSecure else { return stop("secure-field") }
        guard call.tool == .clickPoint || target.description.place != .unread else { return stop("Target unavailable") }

        let desc = target.description
        let submit = plan.mutation?.submits == true
        var decisions = [MCPPolicy.judge(plan.step, target: desc, changed: changed)]
        var action = "\(call.tool.rawValue) • \(TextFlattening.snippet(desc.label ?? "focused control", limit: 48))"
        if case let .click(point) = plan.step {
            action = "Click at \(StepRisk.spot(point)) • " + TextFlattening.snippet(desc.label ?? "unnamed area", limit: 48)
            if desc.kind == nil || desc.labels.isEmpty || desc.place == .unread {
                decisions.append(.ask(reason: "Wield cannot identify a named control here."))
            }
        }
        if let id = plan.control, !view.capture.context.actions.canTarget(control: id) {
            // A duplicated label or incomplete list cannot identify an ordinary session step.
            action += " [\(id)]"
            if let frame = desc.frame { action += String(format: " at %.0f, %.0f", frame.minX, frame.minY) }
            decisions.append(.ask(reason: "Confirm this control once."))
        }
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
        let approved = !risky && !paused && grant?.use(window: view.identity, now: Self.now) == true
        if !approved {
            guard !batch else { return stop("Batch stopped before a step requiring approval") }
            grant = nil
            guard await ask(view, action: action, session: !risky) else { return stop("Physical approval required") }
            guard await reader.recheck(target, step: plan.step, view: view, label: label),
                  front?.processIdentifier == pid else { return stop("Target changed during approval") }
            paused = false
            if !risky {
                grant = MCPPolicy.Grant(window: view.identity, start: Self.now)
                _ = grant?.use(window: view.identity, now: Self.now)
            }
        }
        if approved, label != nil, !(await reader.recheck(target, step: plan.step, view: view, label: label)) {
            return stop("Target changed during approval")
        }
        if submit, let reason = budget.consume(agent, now: Self.now) { return stop(reason) }
        guard authorized(), !budget.expired(agent, now: Self.now) else { return stop("Authorization expired") }
        do {
            try audit.append(agent: agent.id, bundle: view.bundle, kind: call.tool, control: plan.control,
                             verdict: approved ? .auto : .asked)
        } catch { return MCPResult("Audit unavailable", failed: true) }

        let work = Task { @MainActor in
            await self.apply(plan, to: target, view: view, verdict: approved ? .auto : .asked)
        }
        return await finish(work, call: call, view: view, changesForm: MCPPolicy.changesForm(plan.step, target: desc),
                            verdict: approved ? .auto : .asked, control: plan.control)
    }

    func finish(_ work: Task<Bool, Never>, call: MCPCall, view: MCPWindow, changesForm: Bool,
                verdict: ActivityVerdict = .asked, control: Int? = nil) async -> MCPResult {
        running = work
        watch()
        let completed = await work.value
        running = nil
        // The audit already contains the decision. Never record a second denial after dispatch.
        if !(await reader.stillFront(view)) { invalidate() }
        history?.dispatched(call.tool, verdict, paused ? .paused : completed ? .completed : .failed, control: control)
        if paused { return MCPResult("Paused by user input", failed: true) }
        guard completed else {
            return MCPResult("Step unconfirmed. Check the window before retrying.", failed: true)
        }
        if changesForm { changed = true }
        return MCPResult("\(call.tool.rawValue): done")
    }

    private func apply(_ plan: Plan, to target: ActTarget, view: MCPWindow, verdict: ActivityVerdict) async -> Bool {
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
            history?.typedBeforeSubmit(verdict, control: plan.control)
            let key = ActionStep.key(.return, modifiers: [])
            guard await reader.mcpMatches(target, step: key, view: view), authorized(),
                  !budget.expired(agent, now: Self.now), !Task.isCancelled else { return false }
            do {
                try audit.append(agent: agent.id, bundle: view.bundle, kind: .press, control: plan.control, verdict: .asked)
                var pressed = false
                defer {
                    let outcome: ActivityOutcome = paused || Task.isCancelled ? .paused : pressed ? .completed : .failed
                    history?.finish(.press, .asked, outcome, control: plan.control)
                }
                pressed = try await InputPoster.press(.return, modifiers: [], into: view.capture.pid) == nil
                return pressed
            } catch { return false }
        }
        do {
            switch plan.step {
            case let .click(point):
                guard try await InputPoster.move(to: point) == nil,
                      await reader.mcpMatches(target, step: plan.step, view: view),
                      front?.processIdentifier == view.capture.pid, authorized(), Self.now < deadline,
                      !Task.isCancelled else { return false }
                return try await InputPoster.click(at: point) == nil
            case let .key(key, modifiers):
                return try await InputPoster.press(key, modifiers: modifiers, into: view.capture.pid) == nil
            case let .scroll(point, lines):
                return try await InputPoster.scroll(at: point, lines: lines) == nil
            default: return false
            }
        } catch { return false }
    }
}
