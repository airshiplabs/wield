import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

extension StepRiskTests {
    /// A field Wield read: its frame, its kind, and its label. But the walk up from it to its
    /// window failed, so Wield cannot tell whether a web page holds it.
    static func unplaced(_ kind: PointControl.Kind?, _ label: String?, takesText: Bool = false) -> StepTarget {
        StepTarget(appPID: editorPID, appName: "Editor", kind: kind, label: label, isSecure: false, takesText: takesText, frame: spot, place: .unread)
    }

    /// A step that acts runs with no ask only at a target Wield read and placed. Any target it
    /// could not read, or could not place, asks, whatever the step.
    static let positiveRuleRows: [RiskRow] = [
        RiskRow("a type at the focused field while Wield cannot read what has the keyboard asks", .type(text: "Thanks!", control: nil),
                at: noElement, gives: .verdict(.ask(reason: "Wield cannot tell what has the keyboard in Editor."))),
        RiskRow("a type at the focused field with no target asks", .type(text: "Thanks!", control: nil), at: nil,
                gives: .verdict(.ask(reason: "Wield cannot tell what has the keyboard."))),
        RiskRow("a type into a control Wield cannot read asks", .type(text: "Thanks!", control: 1), at: noElement,
                gives: .verdict(.ask(reason: "Wield cannot read that control in Editor."))),
        RiskRow("a replace in a field Wield cannot read asks", .replace(text: "Hello"), at: noElement,
                gives: .verdict(.ask(reason: "Wield cannot read the field in Editor."))),
        RiskRow("a replace with no target asks", .replace(text: "Hello"), at: nil,
                gives: .verdict(.ask(reason: "Wield cannot read the field."))),
        RiskRow("a type at a focused text area Wield could not place asks", .type(text: "Thanks!", control: nil),
                at: unplaced(.textArea, "Message", takesText: true),
                gives: .verdict(.ask(reason: "Wield cannot tell what has the keyboard in Editor."))),
        RiskRow("a click on a text field Wield could not place asks", click, at: unplaced(.textField, "Subject", takesText: true),
                gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("a click on the button Details where Wield could not place it asks", click, at: unplaced(.button, "Details"),
                gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("a press on a control Wield could not place asks", .press(control: 1), at: unplaced(.button, "Details"),
                gives: .verdict(.ask(reason: "Wield cannot tell what is at this spot in Editor."))),
        RiskRow("a typeAt at a text field Wield could not place asks", typeAt, at: unplaced(.textField, "Subject", takesText: true),
                gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("a scroll at an element Wield could not place asks", .scroll(at: point, lines: 5), at: unplaced(nil, nil),
                gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("a tab while Wield could not place the focused element asks", .key(.tab, modifiers: []),
                at: unplaced(.textArea, "Message", takesText: true),
                gives: .verdict(.ask(reason: "Wield cannot tell what has the keyboard in Editor."))),
        RiskRow("a type into a control Wield read outside a web area runs", .type(text: "Thanks!", control: 1), at: textField,
                gives: .verdict(.run)),
        RiskRow("a press on the button Details Wield read outside a web area runs", .press(control: 1), at: next, gives: .verdict(.run)),
    ]

    /// A mark from the model always asks and never grants. When Wield has its own reason, the
    /// card shows Wield's reason, which says what the step does.
    static let modelMarkRows: [RiskRow] = [
        RiskRow("a click the model marked on the button Send shows Wield's reason", click, at: control(.button, "Send"), marked: true,
                gives: .verdict(.ask(reason: "The button \"Send\" can send or submit something."))),
        RiskRow("a click the model marked in another app shows that the model did not see that app", click, at: next, marked: true,
                pointed: 502, gives: .verdict(.ask(reason: notShownAsk("Editor")))),
        RiskRow("a typeAt the model marked into an unapproved web field shows the field reason and grants no field", typeAt,
                at: webSearch, marked: true, gives: webAskForThisStep("Q3 plan")),
        RiskRow("a scroll the model marked where Wield cannot read the target shows Wield's reason", .scroll(at: point, lines: 5),
                at: noElement, marked: true, gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("a tab the model marked on an approved page asks with the model's reason", .key(.tab, modifiers: []), at: webSearch,
                marked: true, approvedPages: [pageOne],
                gives: .verdict(.ask(reason: "The model says this step sends, deletes, buys, or submits."))),
    ]

    @Test(arguments: modelMarkRows)
    func aModelMarkAlwaysAsksAndShowsWieldsOwnReasonFirst(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    static let numberField = control(.textField, "Quantity", takesText: true)
    static let stepper = control(nil, nil)

    static func afterOne(_ description: String, _ step: ActionStep, at target: StepTarget?, gives expected: RiskRow.Expected) -> RiskRow {
        RiskRow(description, click, at: next, after: [RiskRow.Taken(step: step, target: target)], gives: expected)
    }

    /// Every finished step marks the form as changed for the rest of the task, unless it is
    /// known to change no form value. The mark stays when a button is clicked.
    static let formChangedRows: [RiskRow] = [
        afterOne("after an up arrow on a slider, a click on Details asks", .key(.up, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a down arrow on a slider, a click on Details asks", .key(.down, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a left arrow on a slider, a click on Details asks", .key(.left, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a right arrow on a slider, a click on Details asks", .key(.right, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after home on a slider, a click on Details asks", .key(.home, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after end on a slider, a click on Details asks", .key(.end, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after page up on a slider, a click on Details asks", .key(.pageUp, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after page down on a slider, a click on Details asks", .key(.pageDown, modifiers: []), at: slider,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after an up arrow on a stepper, a click on Details asks", .key(.up, modifiers: []), at: stepper,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after an up arrow in a number field, a click on Details asks", .key(.up, modifiers: []), at: numberField,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a down arrow in a number field, a click on Details asks", .key(.down, modifiers: []), at: numberField,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a click on a slider, a click on Details asks", click, at: slider, gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a click on a stepper, a click on Details asks", click, at: stepper, gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a press on a menu button, a click on Details asks", .press(control: 1), at: control(.menuButton, "Size"),
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a click on a combo box, a click on Details asks", click, at: comboBox, gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a press on a text field, a click on Details asks", .press(control: 1), at: textField,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a key with no target, a click on Details asks", .key(.down, modifiers: []), at: nil,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a click with no target, a click on Details asks", click, at: nil, gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a shift tab, a click on Details runs", .key(.tab, modifiers: [.shift]), at: textField, gives: .verdict(.run)),
        afterOne("after a control tab, a click on Details asks", .key(.tab, modifiers: [.control]), at: textField,
                 gives: .verdict(.ask(reason: formChangedAsk))),
        afterOne("after a look, a click on Details runs", .look, at: nil, gives: .verdict(.run)),
        afterOne("after a scroll on a slider, a click on Details runs", .scroll(at: point, lines: 5), at: slider, gives: .verdict(.run)),
        afterOne("after a click on a button, a click on Details runs", click, at: control(.button, "Bold"), gives: .verdict(.run)),
        afterOne("after a press on a button, a click on Details runs", .press(control: 1), at: control(.button, "Bold"), gives: .verdict(.run)),
        afterOne("after a press on a link, a click on Details runs", .press(control: 1), at: help, gives: .verdict(.run)),
        afterOne("after a click into a text field, a click on Details runs", click, at: textField, gives: .verdict(.run)),
        afterOne("after a click into a text area, a click on Details runs", click, at: textArea, gives: .verdict(.run)),
        afterOne("after a click into an element of no known kind that takes text, a click on Details runs", click,
                 at: unknownTextElement, gives: .verdict(.run)),
        RiskRow("after a typeAt, an approved click on Bold, then a click on Details still asks", click,
                at: control(.button, "Details"),
                after: [RiskRow.Taken(step: typeAt, target: textArea), RiskRow.Taken(step: click, target: control(.button, "Bold"))],
                gives: .verdict(.ask(reason: "An earlier step in this task can change a form, so clicking this button can submit it."))),
        RiskRow("after a slider arrow, a tab, a scroll, and a button click, a click on the link Help still asks", click, at: help,
                after: [
                    RiskRow.Taken(step: .key(.right, modifiers: []), target: slider),
                    RiskRow.Taken(step: .key(.tab, modifiers: []), target: textField),
                    RiskRow.Taken(step: .scroll(at: point, lines: 5), target: textArea),
                    RiskRow.Taken(step: click, target: next),
                ],
                gives: .verdict(.ask(reason: "An earlier step in this task can change a form, so clicking this link can submit it."))),
    ]

    /// A control whose label sources read differently: the first is what the card names, and
    /// Wield judges each of them.
    static func control(_ kind: PointControl.Kind, sources: [String]) -> StepTarget {
        StepTarget(
            appPID: 501, appName: "Editor", kind: kind, label: sources.first, labels: sources, isSecure: false, takesText: false,
            frame: spot, place: .native
        )
    }

    static func noWordAsk(_ noun: String, _ label: String) -> RiskRow.Expected {
        .verdict(.ask(reason: "The label of the \(noun) \"\(label)\" has no letter or digit, so Wield cannot tell what it does."))
    }

    /// A list word after "re" or "un" still asks, a label with no letter or digit asks, and every
    /// label source Wield reads is judged, with the one that matched shown.
    static let labelRows: [RiskRow] = [
        labelAsk("Repost", "send or submit something"),
        labelAsk("Resend", "send or submit something"),
        labelAsk("Unsend", "send or submit something"),
        labelAsk("Reorder", "buy or pay"),
        labelAsk("Reshare", "send or submit something"),
        labelAsk("Resubmit", "send or submit something"),
        labelAsk("Reinstall", "change your Mac or an account"),
        labelAsk("Unsubscribe", "change your Mac or an account"),
        labelAsk("Remove", "delete something"),
        RiskRow("a click on the button Reply runs", click, at: control(.button, "Reply"), gives: .verdict(.run)),
        RiskRow("a click on the button Return runs", click, at: control(.button, "Return"), gives: .verdict(.run)),
        RiskRow("a click on the button Under runs", click, at: control(.button, "Under"), gives: .verdict(.run)),
        RiskRow("a click on the button Unread runs", click, at: control(.button, "Unread"), gives: .verdict(.run)),
        RiskRow("a click on the button Record runs", click, at: control(.button, "Record"), gives: .verdict(.run)),
        RiskRow("a click on the button Reading runs", click, at: control(.button, "Reading"), gives: .verdict(.run)),
        RiskRow("a click on the button Re runs", click, at: control(.button, "Re"), gives: .verdict(.run)),
        RiskRow("a click on the button \u{27A4} asks", click, at: control(.button, "\u{27A4}"), gives: noWordAsk("button", "\u{27A4}")),
        RiskRow("a click on the button \u{1F5D1} asks", click, at: control(.button, "\u{1F5D1}"), gives: noWordAsk("button", "\u{1F5D1}")),
        RiskRow("a click on the link \u{2713} asks", click, at: control(.link, "\u{2713}"), gives: noWordAsk("link", "\u{2713}")),
        RiskRow("a click on the button \u{00D7} asks", click, at: control(.button, "\u{00D7}"), gives: noWordAsk("button", "\u{00D7}")),
        RiskRow("a click on the button 4 runs, because a digit is a word Wield can judge", click, at: control(.button, "4"),
                gives: .verdict(.run)),
        RiskRow("a click on the button Details \u{2192} still runs", click, at: control(.button, "Details \u{2192}"), gives: .verdict(.run)),
        RiskRow("a click on a button titled \u{27A4} whose description is Send asks and names Send", click,
                at: control(.button, sources: ["\u{27A4}", "Send"]),
                gives: .verdict(.ask(reason: "The button \"Send\" can send or submit something."))),
        RiskRow("a click on a button whose value is Details and whose child text is Delete asks and names Delete", click,
                at: control(.button, sources: ["Details", "Delete"]),
                gives: .verdict(.ask(reason: "The button \"Delete\" can delete something."))),
        RiskRow("a click on a button titled Details whose description has letters outside English asks and names it", click,
                at: control(.button, sources: ["Details", "L\u{00F6}schen"]),
                gives: .verdict(.ask(reason: "The label of the button \"L\u{00F6}schen\" has letters outside English, so Wield cannot tell what it does."))),
        RiskRow("a click on a button titled \u{27A4} whose description is Details runs", click,
                at: control(.button, sources: ["\u{27A4}", "Details"]), gives: .verdict(.run)),
        RiskRow("on an approved page, a click on the button Repost asks", click, at: webButton("Repost", on: pageOne),
                approvedPages: [pageOne], gives: .verdict(.ask(reason: "The button \"Repost\" can send or submit something."))),
    ]

    @Test(arguments: labelRows)
    func everyLabelSourceIsJudgedAndALabelWithNoWordAsks(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    @Test(arguments: wordListRows)
    func aClickThatCannotBeTakenBackOrSubmitsAFormAsks(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    @Test(arguments: formChangedRows)
    func aButtonOrLinkClickAsksAfterAnyStepThatCanChangeAForm(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    @Test(arguments: positiveRuleRows)
    func aStepRunsWithNoAskOnlyAtATargetWieldReadAndPlaced(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }
}
