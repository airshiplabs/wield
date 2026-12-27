import Foundation

/// One task's state across the replies that carry it out. The view model builds it when the
/// reply to a user message has steps. A phase change that the current phase does not allow
/// changes nothing, as in `ActionRun`. `stepTaken` acts in every phase,
/// because a step that ended after a pause or a Stop did run.
public struct TaskLoop: Sendable, Equatable {
    /// The most steps one task takes, counted across turns. A `look` counts.
    public static let stepLimit = 20

    /// Why a task paused: the user's own pointer or key input, a Wield window over the point
    /// a step needs, or Wield's panel holding the keyboard before a typing step.
    public enum Pause: Sendable, Equatable { case pointer, keyboard, wieldWindow, wieldHasKeys }

    /// Why Wield cannot look at the screen after a batch.
    public enum LookBlocker: Sendable, Equatable { case screenRecording, connection }
    public enum End: Sendable, Equatable { case done, stepLimit, stopped, failed(String), cannotLook(LookBlocker) }
    public enum Phase: Sendable, Equatable {
        case acting, asking, looking, thinking, paused(Pause), ended(End)
    }

    public private(set) var phase: Phase = .acting {
        didSet {
            switch phase {
            case .paused, .ended:
                session = nil
                pending = nil
                question = nil
            default: break
            }
        }
    }
    public private(set) var stepsTaken = 0
    /// True once a step in this task finished that can change a form value, and true until the
    /// task ends. Every later button or link click then asks, because that is how a form gets
    /// submitted. A button click does not clear it. `stepTaken` lists the steps known to change
    /// no form value; every other step sets it.
    public private(set) var formChangedThisTask = false
    private let allowedApps: Set<String>
    public private(set) var question: String?

    private struct Pending: Sendable, Equatable {
        let step: ActionStep
        let target: StepTarget?
        let grant: StepRisk.Grant?
    }
    private var pending: Pending?

    private struct Session: Sendable, Equatable {
        let grant: StepRisk.Grant
        let target: StepTarget
        let start: ContinuousClock.Instant
        var remaining = 9 // Approval itself authorizes the first of ten steps.

        func permits(_ next: StepTarget?, at now: ContinuousClock.Instant) -> Bool {
            guard let next, !next.isSecure, remaining > 0, now >= start, now < start + .seconds(300),
                  next.appPID == target.appPID, next.bundleIdentifier == target.bundleIdentifier,
                  next.appName == target.appName, next.place == target.place else { return false }
            switch grant {
            case .app: return next.place == .native
            case let .field(field): return next.webField == field && next == target
            case let .page(page): return next.place == .web(page: page)
            }
        }
    }
    private var session: Session?

    var approvedWebFields: [WebField] {
        if case let .field(field) = session?.grant { return [field] }
        return []
    }

    var approvedPages: Set<String> {
        if case let .page(page) = session?.grant { return [page] }
        return []
    }

    /// True while another app holds secure keyboard entry. macOS then sends no key press to
    /// Wield's input monitor, so a key press cannot pause the task. Esc still stops it, and a
    /// pointer move still pauses it.
    public var keysHidden = false

    /// Starts acting, or paused when the user's input came while the first reply streamed.
    public let origin: TaskOrigin

    public init(heldInput: Pause? = nil, allowedApps: Set<String> = [], origin: TaskOrigin = .pointed) {
        self.origin = origin
        self.allowedApps = allowedApps
        if let heldInput { phase = .paused(heldInput) }
    }

    public var stepsLeft: Int { max(0, Self.stepLimit - stepsTaken) }

    /// True while a step, a look, or a request can run, so input from the user pauses it.
    public var watchesInput: Bool {
        switch phase {
        case .acting, .looking, .thinking: true
        case .asking, .paused, .ended: false
        }
    }

    /// True while Wield holds Esc in every app to stop the task. A paused task holds none.
    public var holdsEsc: Bool {
        switch phase {
        case .acting, .asking, .looking, .thinking: true
        case .paused, .ended: false
        }
    }

    /// The line under the transcript. While the task watches input and Wield cannot see key
    /// presses, it says so, and names the two ways to halt the task that still work.
    public var status: String {
        guard watchesInput, keysHidden else { return phaseStatus }
        return phaseStatus + " " + Self.keysHiddenNotice
    }

    static let keysHiddenNotice =
        "Another app turned on secure keyboard entry, so Wield cannot see your key presses. Move the pointer to pause, or press Esc to stop."

    private var phaseStatus: String {
        let took = "Wield took \(stepsTaken) \(stepsTaken == 1 ? "step" : "steps")"
        switch phase {
        case .acting: return "Working. \(took)."
        case .asking: return "Waiting for you. \(took)."
        case .looking: return "Looking at the screen. \(took)."
        case .thinking: return "Thinking. \(took)."
        case .paused(.pointer): return "Paused because you moved the pointer."
        case .paused(.keyboard): return "Paused because you pressed a key."
        case .paused(.wieldWindow): return "A Wield window covers the spot Wield needs. Move it, then click Continue."
        case .paused(.wieldHasKeys): return "Paused because Wield's panel has keyboard focus and the next step types."
        case .ended(.done): return "Done. \(took)."
        case .ended(.stepLimit): return "Wield stopped at its limit of \(Self.stepLimit) steps."
        case .ended(.stopped): return "Stopped. \(took)."
        case let .ended(.failed(reason)): return "Failed after \(stepsTaken) \(stepsTaken == 1 ? "step" : "steps"): \(reason)"
        case .ended(.cannotLook(.screenRecording)):
            return "\(took). Turn on Screen Recording so Wield can look at the screen and go on."
        case .ended(.cannotLook(.connection)):
            return """
                \(took). This connection does not send screenshots, so Wield cannot look at the screen and go on. \
                Turn on "Model accepts images" for it in Settings if its model reads images.
                """
        }
    }

    /// Counts a step that started, and sets `formChangedThisTask` unless the step is known to
    /// change no form value.
    public mutating func stepTaken(_ step: ActionStep, target: StepTarget?) {
        stepsTaken += 1
        if !Self.changesNoFormValue(step, target: target) { formChangedThisTask = true }
    }

    /// The steps known to change no form value: a look, a scroll, Tab with or without Shift, a
    /// click or press on a button or a link, and a click into a text field. Any other step, and
    /// any step at a target of no known kind, such as a slider or a stepper, can change one.
    static func changesNoFormValue(_ step: ActionStep, target: StepTarget?) -> Bool {
        switch step {
        case .openApp, .focusApp, .annotate, .windowLayout, .look, .scroll:
            return true
        case let .key(key, modifiers):
            return key == .tab && modifiers.isSubset(of: [.shift])
        case .click where target?.kind == .textField || target?.kind == .textArea:
            return true
        case .click where target != nil && target?.kind == nil && target?.takesText == true:
            return true
        case .click, .press:
            return target?.kind == .button || target?.kind == .link
        case .menu, .replace, .type, .typeAt:
            return false
        }
    }

    mutating func asked() {
        if phase == .acting { phase = .asking }
    }

    mutating func approved() {
        if phase == .asking, question == nil { phase = .acting }
    }

    private static func missingControl(_ step: ActionStep, in scope: ActionScope) -> Int? {
        switch step {
        case let .press(id), let .type(_, id?):
            guard scope.canTarget(control: id) else { return id }
            if case .type = step, case let .element(_, controls, _) = scope,
               !controls.contains(where: { $0.id == id && $0.kind.takesText }) { return id }
            return nil
        default: return nil
        }
    }

    @discardableResult
    private mutating func rejectControl(_ id: Int) -> StepRisk.Verdict {
        session = nil
        pending = nil
        let reason = "Wield cannot use control \(id). Point at the control again."
        question = reason
        phase = .asking
        return .ask(reason: reason)
    }

    /// Called with the target shown on the card and a fresh read before execution.
    /// Only this loop supplies prior approvals. A model cannot submit a grant.
    public mutating func judge(
        _ step: ActionStep, target: StepTarget?, reread: StepTarget?, ownPID: Int32, pointedPID: Int32?,
        markedByModel: Bool, heldShortcuts: Set<KeyChord>, scope: ActionScope = .nothingToActOn,
        now: ContinuousClock.Instant = .now
    ) -> StepRisk.Verdict {
        guard phase == .acting, stepsLeft > 0 else {
            return .refuse(reason: "The task cannot take another step.", check: "task-state")
        }
        guard target == reread else {
            session = nil
            return .refuse(reason: "The target changed.", check: "reread")
        }
        // A look counts toward the task limit but posts no input against a grant.
        if step != .look, session?.permits(target, at: now) != true { session = nil }
        var result = StepRisk.verdict(
            for: step, target: target, ownPID: ownPID, markedByModel: markedByModel,
            formChangedThisTask: formChangedThisTask, heldShortcuts: heldShortcuts, pointedPID: pointedPID,
            approvedWebFields: approvedWebFields, approvedPages: approvedPages, origin: origin
        )
        if case .refuse = result {
            session = nil
            return result
        }
        if let id = Self.missingControl(step, in: scope) { return rejectControl(id) }
        if case .annotate = step, result == .run { return .run }
        if step == .look, result == .run { return .run }
        if result == .run {
            let allowed = target?.bundleIdentifier.map { !$0.isEmpty && allowedApps.contains($0) } == true
            if target?.isSecure == true {
                result = .ask(reason: "This is a password field. " + StepRisk.onlyThisStep)
            } else if session == nil && !allowed {
                if let target, target.place == .native, target.appPID == pointedPID {
                    result = .ask(reason: StepRisk.Grant.app.sentence, grants: .app)
                } else {
                    result = .ask(reason: "Allow this step? " + StepRisk.onlyThisStep)
                }
            }
        }
        if case let .ask(reason, grant) = result {
            pending = Pending(step: step, target: target, grant: grant)
            question = reason
            asked()
        } else {
            session?.remaining -= 1
        }
        return result
    }

    /// The caller verifies physical approval. Return only the step the user saw,
    /// once, and only if a new read still agrees. Reuse requires explicit consent.
    public mutating func approve(
        reread: StepTarget?, reuse: Bool = false, now: ContinuousClock.Instant = .now
    ) -> ActionStep? {
        guard phase == .asking, let pending else { return nil }
        self.pending = nil
        question = nil
        session = nil
        guard pending.target == reread else {
            phase = .ended(.failed("The target changed."))
            return nil
        }
        if reuse, let grant = pending.grant, let reread, !reread.isSecure {
            session = Session(grant: grant, target: reread, start: now)
        }
        approved()
        return pending.step
    }

    /// Rule B, from acting. The first match wins. `finishesTask` is true only when the plan
    /// finishes the task and the limit cut no step from the batch. A failed step also ends a
    /// task that a pause reached after the step began, because a pause must not hide it.
    public mutating func batchEnded(finishesTask: Bool, failure: String?, lookBlocker: LookBlocker?) {
        if case .paused = phase, let failure {
            phase = .ended(.failed(failure))
            return
        }
        guard phase == .acting else { return }
        if let failure {
            phase = .ended(.failed(failure))
        } else if finishesTask {
            phase = .ended(.done)
        } else if stepsLeft == 0 {
            phase = .ended(.stepLimit)
        } else if let lookBlocker {
            phase = .ended(.cannotLook(lookBlocker))
        } else {
            phase = .looking
        }
    }

    /// Looking to thinking: the screenshot is taken and the next request goes out.
    public mutating func looked() {
        if phase == .looking { phase = .thinking }
    }

    /// Parse before accepting any steps. An unknown number prompts for a new
    /// point, with no pending step that a later approval could authorize.
    public mutating func receive(_ reply: String, scope: ActionScope, picture: ScreenPicture?) throws -> ActionPlan? {
        guard phase == .thinking else { return nil }
        do {
            let plan = try ActionReply.plan(in: reply, scope: scope, picture: picture, origin: origin)
            planArrived(plan, scope: scope)
            return phase == .asking ? nil : plan
        } catch ActionReplyError.unknownControl(let id) {
            rejectControl(id)
            return nil
        }
    }

    /// Thinking to acting with steps, or to done with none.
    public mutating func planArrived(_ plan: ActionPlan, scope: ActionScope = .nothingToActOn) {
        guard phase == .thinking else { return }
        for step in plan.steps {
            if let id = Self.missingControl(step, in: scope) {
                rejectControl(id)
                return
            }
        }
        phase = plan.steps.isEmpty ? .ended(.done) : .acting
    }

    /// Acting, looking, or thinking to paused. Asking watches no input, and the first reason
    /// of a paused loop stays.
    public mutating func pause(_ why: Pause) {
        switch phase {
        case .acting, .looking, .thinking: phase = .paused(why)
        case .asking, .paused, .ended: return
        }
    }

    /// True when Continue may start the next turn: the loop is paused, the reply the pause cut
    /// off has stopped streaming, and no run is still stopping. A cancel cannot cut short a
    /// step in flight, and that step's end must not land in the next turn.
    public func canContinue(streaming: Bool, runs: some Sequence<ActionRun>) -> Bool {
        guard case .paused = phase, !streaming else { return false }
        return !runs.contains { if case .stopping = $0.phase { true } else { false } }
    }

    /// Continue, rule C from paused. The first match wins.
    public mutating func resume(lookBlocker: LookBlocker?) {
        guard case .paused = phase else { return }
        if stepsLeft == 0 {
            phase = .ended(.stepLimit)
        } else if let lookBlocker {
            phase = .ended(.cannotLook(lookBlocker))
        } else {
            phase = .looking
        }
    }

    public mutating func stop() {
        switch phase {
        case .acting, .asking, .looking, .thinking, .paused: phase = .ended(.stopped)
        case .ended: return
        }
    }

    /// A permission block in acting, a failed look, or a parse or connection error.
    public mutating func fail(_ reason: String) {
        switch phase {
        case .acting, .looking, .thinking: phase = .ended(.failed(reason))
        case .asking, .paused, .ended: return
        }
    }
}
