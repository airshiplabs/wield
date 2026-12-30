import Foundation

/// How a done step reached the screen.
public enum StepVia: Sendable, Equatable {
    case accessibility, pointer, keyboard, pointerInstead, screen

    /// The result line the card shows under a done step.
    public var resultLine: String {
        switch self {
        case .accessibility: "Done through Accessibility."
        case .pointer: "Done with the pointer."
        case .keyboard: "Done with the keyboard."
        case .pointerInstead: "Done with the pointer, because Accessibility could not press it."
        case .screen: "Looked at the screen."
        }
    }
}

public enum StepResult: Sendable, Equatable {
    case done(via: StepVia)
    case failed(reason: String)
    /// Typing that stopped between characters on a pause or a stop. Not a failure.
    case interrupted(typed: Int, of: Int)
}

/// What a step that came back failed means for its run. The user's own input cancels a run,
/// and the same input can change what the step read right before it acted: the keyboard focus,
/// the field's text, the target, or the app in front. Such a failure of a step that did
/// nothing, in a run that was cancelled, is the pause: the run records no failure, so the task
/// pauses with Continue. Every other failure shows and ends the task, so a real failure, and a
/// step that acted in whole or in part, still show.
public enum FailedStep {
    /// The checks of a failure that a change by the user's input can cause before a step acts.
    public static let changeChecks: Set<String> = [
        // The keyboard focus or the app in front changed.
        "focus-changed", "other-window", "no-new-field", "key-app-changed",
        // The field's text changed.
        "stale-text", "changed-while-working",
        // The target changed.
        "role", "subrole", "label", "covered", "changed-under-pointer", "changed-after-approval",
    ]

    /// True when the run records the failure as its pause, whatever the step's kind.
    public static func isPause(check: String, acted: Bool, cancelled: Bool) -> Bool {
        cancelled && !acted && changeChecks.contains(check)
    }

    /// A failed text step's reason. `reason` stands while no write call returned success, and
    /// it can say that Wield changed nothing. Once one did, the app can still apply that write
    /// after Wield's last read, as Chrome does, so the step gives `cause`, which claims nothing
    /// about the text, and says that Wield may have changed it.
    public static func textReason(_ reason: String, cause: String, wrote: Bool, appName: String) -> String {
        wrote ? "\(cause) Wield may have changed the text in \(TextFlattening.appName(appName)). Look at the field." : reason
    }
}

public struct ActionRun: Sendable, Equatable {
    public enum StepState: Sendable, Equatable {
        case pending
        case done(StepVia)
        case failed(String)
        case skipped
        case interrupted(typed: Int, of: Int)
    }

    public enum StopReason: Sendable, Equatable {
        case user
        /// The task reached `TaskLoop.stepLimit` before this run's last step.
        case limit
        case paused(TaskLoop.Pause)
    }

    /// Why a chunk ended before its last step.
    public enum Halt: Sendable, Equatable {
        case ask(reason: String, target: StepTarget?)
        case limit
        case pause(TaskLoop.Pause)
    }

    /// The user's yes to one step and the target Wield showed in the ask.
    public struct Approval: Sendable, Equatable {
        public let step: Int
        public let target: StepTarget?
    }

    public enum Phase: Sendable, Equatable {
        case running
        case stopping(StopReason)
        /// Wield asks the user before step `step`, an index into `steps`.
        case waiting(step: Int, reason: String, target: StepTarget?)
        case finished
        case stopped(StopReason)
        case blocked(reason: String)
    }

    public let steps: [ActionStep]
    public let markedByModel: Set<Int>
    public let replacing: String?
    public private(set) var states: [StepState]
    /// What Wield read at each step right before it, or nil before that read.
    public private(set) var targets: [StepTarget?]
    public private(set) var phase: Phase
    /// Set by `approve()`, cleared when that step records a result or the run stops.
    public private(set) var approval: Approval?

    public init(plan: ActionPlan, replacing: String?) {
        steps = plan.steps
        markedByModel = plan.markedByModel
        self.replacing = replacing
        states = Array(repeating: .pending, count: plan.steps.count)
        targets = Array(repeating: nil, count: plan.steps.count)
        phase = .running
    }

    /// From waiting only: runs again and binds the approval to the step and target it asked about.
    public mutating func approve() {
        guard case let .waiting(step, _, target) = phase else { return }
        approval = Approval(step: step, target: target)
        phase = .running
    }

    public mutating func setTarget(_ target: StepTarget?, at index: Int) {
        guard targets.indices.contains(index) else { return }
        targets[index] = target
    }

    /// Sets the first pending step to the result. A failure skips every later pending step.
    public mutating func record(_ result: StepResult) {
        guard isActing, let index = states.firstIndex(of: .pending) else { return }
        if approval?.step == index { approval = nil }
        switch result {
        case let .done(via):
            states[index] = .done(via)
        case let .failed(reason):
            states[index] = .failed(reason)
            for later in states.indices.dropFirst(index + 1) where states[later] == .pending {
                states[later] = .skipped
            }
        case let .interrupted(typed, total):
            states[index] = .interrupted(typed: typed, of: total)
        }
    }

    /// The run task's last call. It is the only exit from `stopping`, so a stopped run stays
    /// acting until the step in flight ends. An ask waits at the first pending step. A failed
    /// step ends the run finished even when a pause landed after it, so the failure shows and
    /// ends the task.
    public mutating func chunkEnded(halt: Halt?) {
        switch (phase, halt) {
        case let (.running, .ask(reason, target)?):
            guard let next = states.firstIndex(of: .pending) else {
                phase = .finished
                return
            }
            phase = .waiting(step: next, reason: reason, target: target)
        case (.running, .limit?):
            phase = .stopped(.limit)
        case let (.running, .pause(why)?):
            phase = .stopped(.paused(why))
        case (.running, nil):
            phase = .finished
        case (.stopping(.paused), _) where firstFailure != nil:
            phase = .finished
        case let (.stopping(reason), _):
            phase = .stopped(reason)
        default:
            return
        }
    }

    public mutating func stop(_ reason: StopReason) {
        approval = nil
        switch phase {
        case .running: phase = .stopping(reason)
        case .waiting: phase = .stopped(reason)
        default: return
        }
    }

    /// Ends the run with no step taken, before any step ran or while it waits.
    public mutating func block(reason: String) {
        switch phase {
        case .running where states.allSatisfy({ $0 == .pending }), .waiting:
            phase = .blocked(reason: reason)
        default:
            return
        }
    }

    public var summary: String? {
        switch phase {
        case .running, .waiting:
            return nil
        case .finished:
            if let failure = firstFailure {
                return "Step \(failure.number) of \(steps.count) failed: \(failure.reason)"
            }
            return "Done. Ran \(doneCount) of \(stepCount)."
        case let .blocked(reason):
            return doneCount == 0 ? "Nothing ran. \(reason)" : "Ran \(doneCount) of \(stepCount). \(reason)"
        case .stopping:
            return "Stopping after the current step."
        case .stopped(.user):
            let stopped = "Stopped. Ran \(doneCount) of \(stepCount)."
            return firstFailure.map { "\(stopped) Step \($0.number) failed: \($0.reason)" }
                ?? interruption.map { "\(stopped) \($0)" } ?? stopped
        case .stopped(.limit):
            return "Stopped at the limit. Ran \(doneCount) of \(stepCount)."
        case .stopped(.paused):
            let paused = "Paused. Ran \(doneCount) of \(stepCount)."
            return interruption.map { "\(paused) \($0)" } ?? paused
        }
    }

    /// The line added after the reply in later requests, so the model never reads a step as
    /// done when it did not run.
    public var historyNote: String {
        let ran = "Wield ran \(doneCount) of \(steps.count) proposed \(steps.count == 1 ? "step" : "steps")"
        switch phase {
        case .finished:
            return firstFailure.map { "(\(ran). Step \($0.number) failed: \(PromptComposer.failureTagged($0.reason)))" } ?? "(\(ran).)"
        case .stopped(.user):
            return "(\(ran), then the user stopped the run.\(interruption.map { " \($0)" } ?? ""))"
        case .stopped(.limit):
            return "(\(ran), then Wield stopped at its limit of \(TaskLoop.stepLimit) steps.)"
        case let .stopped(.paused(why)):
            return "(\(ran), then the run paused because \(Self.pauseCause(why)).\(interruption.map { " \($0)" } ?? ""))"
        case let .blocked(reason):
            return "(\(ran). \(PromptComposer.failureTagged(reason)))"
        case .running, .stopping, .waiting:
            return "(\(ran) so far.)"
        }
    }

    /// "Step N stopped after typing T of M characters." for the interrupted step, if any.
    private var interruption: String? {
        for (index, state) in states.enumerated() {
            if case let .interrupted(typed, total) = state {
                return "Step \(index + 1) stopped after typing \(typed) of \(total) characters."
            }
        }
        return nil
    }

    private static func pauseCause(_ why: TaskLoop.Pause) -> String {
        switch why {
        case .pointer: "the user moved the pointer"
        case .keyboard: "the user pressed a key"
        case .wieldWindow: "a Wield window covered the spot the next step needed"
        case .wieldHasKeys: "Wield's panel had keyboard focus and the next step types"
        }
    }

    private var isActing: Bool {
        switch phase {
        case .running, .stopping: true
        default: false
        }
    }

    private var doneCount: Int {
        states.filter { if case .done = $0 { true } else { false } }.count
    }

    private var stepCount: String { steps.count == 1 ? "1 step" : "\(steps.count) steps" }

    private var firstFailure: (number: Int, reason: String)? {
        for (index, state) in states.enumerated() {
            if case let .failed(reason) = state { return (index + 1, reason) }
        }
        return nil
    }
}
