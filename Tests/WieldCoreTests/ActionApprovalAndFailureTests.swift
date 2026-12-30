import Foundation
import Testing
@testable import WieldCore

struct ApprovalRow: Sendable, CustomTestStringConvertible {
    enum Outcome: Sendable, Equatable {
        case approval(step: Int, target: StepTarget?)
        case noApproval
        case unchanged(Bool)
        case match(Bool)

        init(approvalOf run: ActionRun) {
            self = run.approval.map { .approval(step: $0.step, target: $0.target) } ?? .noApproval
        }
    }

    let testDescription: String
    let expected: Outcome
    let act: @Sendable () -> Outcome

    init(_ testDescription: String, expected: Outcome, act: @escaping @Sendable () -> Outcome) {
        self.testDescription = testDescription
        self.expected = expected
        self.act = act
    }
}

extension ActionRunTests {
    static let send = StepTarget(
        appPID: 501, appName: "Mail", kind: .button, label: "Send", isSecure: false, takesText: false,
        frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
    )
    static let sendAsk = ActionRun.Halt.ask(reason: "The button \"Send\" can send or submit something.", target: send)
    static let twoClicks = ActionPlan(
        steps: [.click(at: CGPoint(x: 412, y: 300)), .click(at: CGPoint(x: 630, y: 94))], markedByModel: [], finishesTask: false
    )
    static let webArea = CGRect(x: 0, y: 120, width: 1280, height: 700)

    static let approvalRows: [ApprovalRow] = [
        ApprovalRow("approve() from waiting binds the step Wield asked about and its target", expected: .approval(step: 1, target: send)) {
            var run = ActionRun(plan: twoClicks, replacing: nil)
            run.record(.done(via: .pointer))
            run.chunkEnded(halt: sendAsk)
            run.approve()
            return ApprovalRow.Outcome(approvalOf: run)
        },
        ApprovalRow("a second approve() changes nothing", expected: .unchanged(true)) {
            var run = ActionRun(plan: twoClicks, replacing: nil)
            run.record(.done(via: .pointer))
            run.chunkEnded(halt: sendAsk)
            run.approve()
            let approvedOnce = run
            run.approve()
            return .unchanged(run == approvedOnce)
        },
        ApprovalRow("approve() on a run that is running changes nothing", expected: .unchanged(true)) {
            let fresh = ActionRun(plan: twoClicks, replacing: nil)
            var run = fresh
            run.approve()
            return .unchanged(run == fresh)
        },
        ApprovalRow("a result for the approved step clears the approval", expected: .noApproval) {
            var run = ActionRun(plan: twoClicks, replacing: nil)
            run.record(.done(via: .pointer))
            run.chunkEnded(halt: sendAsk)
            run.approve()
            run.record(.done(via: .pointer))
            return ApprovalRow.Outcome(approvalOf: run)
        },
        ApprovalRow("a stop clears the approval", expected: .noApproval) {
            var run = ActionRun(plan: twoClicks, replacing: nil)
            run.record(.done(via: .pointer))
            run.chunkEnded(halt: sendAsk)
            run.approve()
            run.stop(.user)
            return ApprovalRow.Outcome(approvalOf: run)
        },
        ApprovalRow("the same target read again matches", expected: .match(true)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .button, label: "Send", isSecure: false, takesText: false,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("a frame moved by 1 point does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .button, label: "Send", isSecure: false, takesText: false,
                frame: CGRect(x: 601, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("another label does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .button, label: "Archive", isSecure: false, takesText: false,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("another kind does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .link, label: "Send", isSecure: false, takesText: false,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("another app pid does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 502, appName: "Mail", kind: .button, label: "Send", isSecure: false, takesText: false,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("another secure flag does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .button, label: "Send", isSecure: true, takesText: false,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("another takes-text flag does not match", expected: .match(false)) {
            .match(send == StepTarget(
                appPID: 501, appName: "Mail", kind: .button, label: "Send", isSecure: false, takesText: true,
                frame: CGRect(x: 600, y: 80, width: 60, height: 28), place: .native
            ))
        },
        ApprovalRow("two unreadable targets in one app with equal flags and frames match", expected: .match(true)) {
            .match(
                StepTarget(appPID: 900, appName: "Google Chrome", kind: nil, label: nil, isSecure: false, takesText: false, frame: webArea, place: .native)
                    == StepTarget(appPID: 900, appName: "Google Chrome", kind: nil, label: nil, isSecure: false, takesText: false, frame: webArea, place: .native)
            )
        },
        ApprovalRow("two targets with no element in two apps do not match", expected: .match(false)) {
            .match(
                StepTarget(appPID: 501, appName: "Mail", kind: nil, label: nil, isSecure: false, takesText: false, frame: nil, place: .unread)
                    == StepTarget(appPID: 777, appName: "Notes", kind: nil, label: nil, isSecure: false, takesText: false, frame: nil, place: .unread)
            )
        },
    ]

    @Test(arguments: approvalRows)
    func anApprovalCoversOneStepAndTheTargetWieldShowed(_ row: ApprovalRow) {
        #expect(row.act() == row.expected)
    }
}

struct FailedStepRow: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let check: String
    let acted: Bool
    let cancelled: Bool
    let pauses: Bool

    init(_ testDescription: String, check: String, acted: Bool = false, cancelled: Bool = true, pauses: Bool) {
        self.testDescription = testDescription
        self.check = check
        self.acted = acted
        self.cancelled = cancelled
        self.pauses = pauses
    }
}

/// The user's own input cancels a run, and the same input can change what a step read right
/// before it acted. One rule, by the failure's cause and not by the step's kind, decides
/// whether a failed step in a cancelled run is the pause or a failure.
@Suite struct FailedStepTests {
    static let rows: [FailedStepRow] = [
        FailedStepRow("a replace whose text the user changed, in a cancelled run, pauses", check: "stale-text", pauses: true),
        FailedStepRow("a replace whose text changed while Wield wrote, in a cancelled run, pauses", check: "changed-while-working",
                      pauses: true),
        FailedStepRow("a type with a control whose label changed, in a cancelled run, pauses", check: "label", pauses: true),
        FailedStepRow("a type with a control whose role changed, in a cancelled run, pauses", check: "role", pauses: true),
        FailedStepRow("a type at the focus that moved, in a cancelled run, pauses", check: "focus-changed", pauses: true),
        FailedStepRow("a type at the focus that moved to another window, in a cancelled run, pauses", check: "other-window",
                      pauses: true),
        FailedStepRow("a type after a press with no new field, in a cancelled run, pauses", check: "no-new-field", pauses: true),
        FailedStepRow("a press whose centre something covered, in a cancelled run, pauses", check: "covered", pauses: true),
        FailedStepRow("a press whose centre changed under the pointer, in a cancelled run, pauses", check: "changed-under-pointer",
                      pauses: true),
        FailedStepRow("a key at a focus that moved, in a cancelled run, pauses", check: "focus-changed", pauses: true),
        FailedStepRow("a key after another app came to the front, in a cancelled run, pauses", check: "key-app-changed", pauses: true),
        FailedStepRow("a click whose point changed under the pointer, in a cancelled run, pauses", check: "changed-under-pointer",
                      pauses: true),
        FailedStepRow("a scroll whose point changed under the pointer, in a cancelled run, pauses", check: "changed-under-pointer",
                      pauses: true),
        FailedStepRow("an approved click whose target changed, in a cancelled run, pauses", check: "changed-after-approval",
                      pauses: true),
        FailedStepRow("a typeAt that clicked and then saw no field focus, in a cancelled run, fails", check: "no-field-focus",
                      acted: true, pauses: false),
        FailedStepRow("a no-field-focus failure is never the pause: only a typeAt that clicked gives it", check: "no-field-focus",
                      pauses: false),
        FailedStepRow("a replace whose write call returned success before the text read as changed, in a cancelled run, fails",
                      check: "changed-while-working", acted: true, pauses: false),
        FailedStepRow("a typeAt that typed some text before another app came to the front, in a cancelled run, fails",
                      check: "key-app-changed", acted: true, pauses: false),
        FailedStepRow("a replace whose text the user changed, in a run that goes on, fails", check: "stale-text", cancelled: false,
                      pauses: false),
        FailedStepRow("a key at a focus that moved, in a run that goes on, fails", check: "focus-changed", cancelled: false,
                      pauses: false),
        FailedStepRow("a press Accessibility cannot do, in a cancelled run, fails", check: "press-action", pauses: false),
        FailedStepRow("a step with Accessibility turned off, in a cancelled run, fails", check: "ax-api-disabled", pauses: false),
        FailedStepRow("a write whose result Wield did not expect, in a cancelled run, fails", check: "unexpected-result",
                      pauses: false),
        FailedStepRow("a click macOS made no event for, in a cancelled run, fails", check: "no-event", pauses: false),
        FailedStepRow("a step the gate refused, in a cancelled run, fails", check: "own-window", pauses: false),
    ]

    @Test(arguments: rows)
    func aFailureFromAChangeTheUsersInputCanCauseIsThePauseOfACancelledRun(_ row: FailedStepRow) {
        #expect(FailedStep.isPause(check: row.check, acted: row.acted, cancelled: row.cancelled) == row.pauses)
    }

    /// Once a text write call returned success, the app can apply the write after Wield's last
    /// read, as Chrome does. So whatever failed after it, the card and the model read that Wield
    /// may have changed the text, and never that it changed nothing.
    @Test func aTextStepThatFailedAfterAWriteCallReturnedSuccessSaysWieldMayHaveChangedTheText() {
        let reason = "The text in Chrome changed while Wield worked, so Wield changed nothing."
        let cause = "The text in Chrome changed while Wield worked."
        #expect(FailedStep.textReason(reason, cause: cause, wrote: true, appName: "Chrome")
            == "The text in Chrome changed while Wield worked. Wield may have changed the text in Chrome. Look at the field.")
        #expect(FailedStep.textReason(reason, cause: cause, wrote: false, appName: "Chrome") == reason)
    }
}

extension ActionReplyTests {
    @Test func controlNumbersCannotBeBooleans() {
        let scope = ActionScope.element(text: .readOnly, controls: [
            PointControl(id: 0, kind: .textField, label: "Title"),
            PointControl(id: 1, kind: .textField, label: "Name"),
        ], listCut: false)
        for value in ["true", "false"] {
            for action in ["press", "type"] {
                let reply = #"<wield_actions>[{"action":"\#(action)","control":\#(value),"text":"A"}]</wield_actions>"#
                #expect(throws: ActionReplyError.malformed("step 1 has no control number")) {
                    try ActionReply.plan(in: reply, scope: scope, picture: nil)
                }
            }
        }
    }
}

extension ActionReplyTests {
    @Test func secureControlsHaveNoLabelOrAction() {
        let control = PointControl(id: 1, kind: .textField, label: "Fixture sample", isSecure: true)
        let scope = ActionScope.element(text: .readOnly, controls: [control], listCut: false)
        let context = PointContext(appName: "Fixture", actions: scope)
        #expect(control.label == nil)
        #expect(!scope.canTarget(control: 1))
        #expect(!PromptComposer.describeActions(context, image: .none).contains("Fixture sample"))
        for action in ["press", "type"] {
            let reply = #"<wield_actions>[{"action":"\#(action)","control":1,"text":"Example"}]</wield_actions>"#
            #expect(throws: ActionReplyError.unlabeledControl) {
                try ActionReply.plan(in: reply, scope: scope, picture: nil)
            }
        }
    }
}
