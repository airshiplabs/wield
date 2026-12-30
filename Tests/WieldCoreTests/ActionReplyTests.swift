import Foundation
import Testing
@testable import WieldCore

// Acceptance tests for docs/plans/2026-12-14-computer-control-actions.
// Each test names its slice. Run one slice with `swift test --filter '<test names>'`.

@Suite struct ActionReplyTests {
    private let editable = ActionScope.element(text: .replaceable, controls: [], listCut: false)

    // Slice 1
    @Test func readsAReplaceBlockOrSaysWhyItCannot() throws {
        // A reply with no block, and a block of []: no steps and no error.
        #expect(try ActionReply.plan(in: "It means the build failed.", scope: nil, picture: nil).steps == [])
        #expect(try ActionReply.plan(in: "Nothing to change.\n<wield_actions>[]</wield_actions>", scope: editable, picture: nil).steps == [])

        // Text, then a block: the text shows, and the step is one trimmed replace.
        let reply = """
            I fixed the spelling.
            <wield_actions>[{"action":"replace","text":"  the cat sat \\n"}]</wield_actions>
            """
        #expect(ActionReply.visibleText(reply).trimmingCharacters(in: .whitespacesAndNewlines) == "I fixed the spelling.")
        #expect(try ActionReply.plan(in: reply, scope: editable, picture: nil).steps == [.replace(text: "the cat sat")])

        // A block inside a Markdown code fence: steps parse, and the fence lines do not show.
        let fenced = """
            Here is the fix.
            ```
            <wield_actions>[{"action":"replace","text":"the cat sat"}]</wield_actions>
            ```
            """
        #expect(ActionReply.visibleText(fenced).trimmingCharacters(in: .whitespacesAndNewlines) == "Here is the fix.")
        #expect(try ActionReply.plan(in: fenced, scope: editable, picture: nil).steps == [.replace(text: "the cat sat")])

        // Extra keys in a step are ignored. An empty replace is accepted.
        let extraKey = #"<wield_actions>[{"action":"replace","text":"Hi","reason":"typo"}]</wield_actions>"#
        #expect(try ActionReply.plan(in: extraKey, scope: editable, picture: nil).steps == [.replace(text: "Hi")])
        let empty = #"<wield_actions>[{"action":"replace","text":""}]</wield_actions>"#
        #expect(try ActionReply.plan(in: empty, scope: editable, picture: nil).steps == [.replace(text: "")])

        // Step text of 10,000 characters is accepted. 10,001 gives textTooLong(step: 1).
        let longest = String(repeating: "a", count: 10_000)
        let atLimit = #"<wield_actions>[{"action":"replace","text":""# + longest + #""}]</wield_actions>"#
        #expect(try ActionReply.plan(in: atLimit, scope: editable, picture: nil).steps == [.replace(text: longest)])
        let overLimit = #"<wield_actions>[{"action":"replace","text":""# + longest + #"a"}]</wield_actions>"#
        #expect(throws: ActionReplyError.textTooLong(step: 1)) {
            try ActionReply.plan(in: overLimit, scope: editable, picture: nil).steps
        }

        // An open tag with no close tag: the shown text stops at the tag, and steps give unfinished.
        let unfinished = """
            Fixing it now.
            <wield_actions>[{"action":"replace",
            """
        #expect(ActionReply.visibleText(unfinished).trimmingCharacters(in: .whitespacesAndNewlines) == "Fixing it now.")
        #expect(throws: ActionReplyError.unfinished) {
            try ActionReply.plan(in: unfinished, scope: editable, picture: nil).steps
        }

        // Two blocks give moreThanOneList.
        let twoBlocks = """
            <wield_actions>[{"action":"replace","text":"one"}]</wield_actions>
            <wield_actions>[{"action":"replace","text":"two"}]</wield_actions>
            """
        #expect(throws: ActionReplyError.moreThanOneList) {
            try ActionReply.plan(in: twoBlocks, scope: editable, picture: nil).steps
        }

        // Malformed JSON, the unknown action `drag`, and a replace with no `text` key
        // read "Wield cannot read the actions in this reply: <detail>."
        // `drag` stays unknown in every slice, so this row holds after slice 10 adds `scroll`.
        let malformed = #expect(throws: ActionReplyError.self) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"replace",</wield_actions>"#, scope: editable, picture: nil).steps
        }
        #expect(malformed?.errorDescription?.hasPrefix("Wield cannot read the actions in this reply: ") == true)
        #expect(malformed?.errorDescription?.hasSuffix(".") == true)
        let drag = #expect(throws: ActionReplyError.unknownAction("drag")) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"drag"}]</wield_actions>"#, scope: editable, picture: nil).steps
        }
        #expect(drag?.errorDescription?.hasPrefix("Wield cannot read the actions in this reply: ") == true)
        let noText = #expect(throws: ActionReplyError.self) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"replace"}]</wield_actions>"#, scope: editable, picture: nil).steps
        }
        #expect(noText?.errorDescription?.hasPrefix("Wield cannot read the actions in this reply: ") == true)

        // A second replace gives lateReplace(step: 2).
        let twoReplaces = #"<wield_actions>[{"action":"replace","text":"B"},{"action":"replace","text":"C"}]</wield_actions>"#
        let late = #expect(throws: ActionReplyError.lateReplace(step: 2)) {
            try ActionReply.plan(in: twoReplaces, scope: editable, picture: nil).steps
        }
        #expect(late?.errorDescription == "Step 2 replaces text after an earlier step changed text, and Wield allows one replace, before any typing.")

        // Scope .readOnly gives notEditable. Scope .tooLong gives tooLong.
        let fix = #"<wield_actions>[{"action":"replace","text":"the cat sat"}]</wield_actions>"#
        let readOnly = #expect(throws: ActionReplyError.notEditable) {
            try ActionReply.plan(in: fix, scope: .element(text: .readOnly, controls: [], listCut: false), picture: nil).steps
        }
        #expect(readOnly?.errorDescription == "The text you pointed at is not editable, so Wield cannot replace it.")
        #expect(throws: ActionReplyError.tooLong) {
            try ActionReply.plan(in: fix, scope: .element(text: .tooLong, controls: [], listCut: false), picture: nil).steps
        }

        // Scope .unavailable gives elementStepUnavailable. A nil scope gives cannotAct.
        let dragged = "a dragged area holds no single element"
        let unavailable = #expect(throws: ActionReplyError.elementStepUnavailable(reason: dragged)) {
            try ActionReply.plan(in: fix, scope: .unavailable(reason: dragged), picture: nil).steps
        }
        #expect(unavailable?.errorDescription == "Wield cannot use replace, press, or type with a control here: \(dragged).")
        let noContext = #expect(throws: ActionReplyError.self) {
            try ActionReply.plan(in: fix, scope: nil, picture: nil).steps
        }
        #expect(noContext?.errorDescription?.hasPrefix("Wield cannot act here: ") == true)
    }

    // Slice 3
    @Test func pressNeedsAControlTheCardNamesAlone() throws {
        let replyButton = PointControl(id: 1, kind: .button, label: "Reply")
        let forwardButton = PointControl(id: 2, kind: .button, label: "Forward")
        let message = ActionScope.element(text: .readOnly, controls: [replyButton, forwardButton], listCut: false)
        let pressOne = #"<wield_actions>[{"action":"press","control":1}]</wield_actions>"#
        let pressTwo = #"<wield_actions>[{"action":"press","control":2}]</wield_actions>"#

        // A listed control with a label is accepted.
        #expect(try ActionReply.plan(in: pressOne, scope: message, picture: nil).steps == [.press(control: 1)])

        // Control 0 and control n+1 give unknownControl.
        #expect(throws: ActionReplyError.unknownControl(0)) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"press","control":0}]</wield_actions>"#, scope: message, picture: nil).steps
        }
        #expect(throws: ActionReplyError.unknownControl(3)) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"press","control":3}]</wield_actions>"#, scope: message, picture: nil).steps
        }

        // A button and a link both labeled "Reply" give ambiguousControl.
        let buttonAndLink = ActionScope.element(
            text: .readOnly,
            controls: [PointControl(id: 1, kind: .button, label: "Reply"), PointControl(id: 2, kind: .link, label: "Reply")],
            listCut: false
        )
        let ambiguous = #expect(throws: ActionReplyError.ambiguousControl(label: "Reply")) {
            try ActionReply.plan(in: pressOne, scope: buttonAndLink, picture: nil).steps
        }
        #expect(ambiguous?.errorDescription == "More than one control here is labeled \"Reply\", so point at the one you mean and ask again.")

        // A textField and a textArea both labeled "Comment" give ambiguousControl.
        let fieldAndArea = ActionScope.element(
            text: .readOnly,
            controls: [PointControl(id: 1, kind: .textField, label: "Comment"), PointControl(id: 2, kind: .textArea, label: "Comment")],
            listCut: false
        )
        #expect(throws: ActionReplyError.ambiguousControl(label: "Comment")) {
            try ActionReply.plan(in: pressOne, scope: fieldAndArea, picture: nil).steps
        }

        // Two labels equal in their first 47 characters give ambiguousControl. These are the
        // 48-character card labels of "…to production" and "…to staging".
        let shortened = "Approve the deployment of the billing service t…"
        let sameStart = ActionScope.element(
            text: .readOnly,
            controls: [PointControl(id: 1, kind: .button, label: shortened), PointControl(id: 2, kind: .button, label: shortened)],
            listCut: false
        )
        #expect(throws: ActionReplyError.ambiguousControl(label: shortened)) {
            try ActionReply.plan(in: pressOne, scope: sameStart, picture: nil).steps
        }

        // A text field and a button both labeled "Search": a press on the button is accepted.
        let fieldAndButton = ActionScope.element(
            text: .readOnly,
            controls: [PointControl(id: 1, kind: .textField, label: "Search"), PointControl(id: 2, kind: .button, label: "Search")],
            listCut: false
        )
        #expect(try ActionReply.plan(in: pressTwo, scope: fieldAndButton, picture: nil).steps == [.press(control: 2)])

        // A nil label gives unlabeledControl. A cut list gives controlListCut.
        let unlabeled = #expect(throws: ActionReplyError.unlabeledControl) {
            try ActionReply.plan(
                in: pressOne,
                scope: .element(text: .readOnly, controls: [PointControl(id: 1, kind: .button, label: nil)], listCut: false),
                picture: nil
            ).steps
        }
        #expect(unlabeled?.errorDescription == "The control has no label, so Wield cannot show you which one it would use.")
        let cut = #expect(throws: ActionReplyError.controlListCut) {
            try ActionReply.plan(in: pressOne, scope: .element(text: .readOnly, controls: [replyButton], listCut: true), picture: nil).steps
        }
        #expect(cut?.errorDescription == "The area you pointed at has more controls than Wield lists, so point at a smaller area and ask again.")

        // A list of one control is accepted.
        #expect(try ActionReply.plan(in: pressOne, scope: .element(text: .readOnly, controls: [replyButton], listCut: false), picture: nil).steps == [.press(control: 1)])

        // 10 steps are accepted. 11 give tooManySteps.
        let press = #"{"action":"press","control":1}"#
        let tenPresses = "<wield_actions>[" + Array(repeating: press, count: 10).joined(separator: ",") + "]</wield_actions>"
        let elevenPresses = "<wield_actions>[" + Array(repeating: press, count: 11).joined(separator: ",") + "]</wield_actions>"
        #expect(try ActionReply.plan(in: tenPresses, scope: message, picture: nil).steps == Array(repeating: .press(control: 1), count: 10))
        #expect(throws: ActionReplyError.tooManySteps) {
            try ActionReply.plan(in: elevenPresses, scope: message, picture: nil).steps
        }

        // A replace, then a press, is accepted.
        let replaceThenPress = #"<wield_actions>[{"action":"replace","text":"Thanks"},{"action":"press","control":1}]</wield_actions>"#
        let editableWithReply = ActionScope.element(text: .replaceable, controls: [replyButton], listCut: false)
        #expect(try ActionReply.plan(in: replaceThenPress, scope: editableWithReply, picture: nil).steps == [.replace(text: "Thanks"), .press(control: 1)])
    }

    // Slice 5
    @Test func typeAddsTextOnlyWhereTheCardSays() throws {
        let sendButton = PointControl(id: 1, kind: .button, label: "Send")
        let commentField = PointControl(id: 2, kind: .textField, label: "Comment")
        let form = ActionScope.element(text: .readOnly, controls: [sendButton, commentField], listCut: false)

        // A type with no control, and a type into a listed text control, are accepted.
        let atFocus = #"<wield_actions>[{"action":"type","text":"Thanks!"}]</wield_actions>"#
        #expect(try ActionReply.plan(in: atFocus, scope: form, picture: nil).steps == [.type(text: "Thanks!", control: nil)])
        let intoComment = #"<wield_actions>[{"action":"type","text":"Looks good","control":2}]</wield_actions>"#
        #expect(try ActionReply.plan(in: intoComment, scope: form, picture: nil).steps == [.type(text: "Looks good", control: 2)])

        // Empty text gives missingText.
        #expect(throws: ActionReplyError.missingText(step: 1)) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"type","text":""}]</wield_actions>"#, scope: form, picture: nil).steps
        }

        // A control that takes no text gives takesNoText.
        #expect(throws: ActionReplyError.takesNoText(control: 1)) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"type","text":"Hi","control":1}]</wield_actions>"#, scope: form, picture: nil).steps
        }

        // A textField and a textArea both labeled "Comment" give ambiguousControl.
        let fieldAndArea = ActionScope.element(
            text: .readOnly,
            controls: [PointControl(id: 1, kind: .textField, label: "Comment"), PointControl(id: 2, kind: .textArea, label: "Comment")],
            listCut: false
        )
        let typeIntoOne = #"<wield_actions>[{"action":"type","text":"Looks good","control":1}]</wield_actions>"#
        let ambiguous = #expect(throws: ActionReplyError.ambiguousControl(label: "Comment")) {
            try ActionReply.plan(in: typeIntoOne, scope: fieldAndArea, picture: nil).steps
        }
        #expect(ambiguous?.errorDescription == "More than one control here is labeled \"Comment\", so point at the one you mean and ask again.")

        // A cut list gives controlListCut.
        let cutList = ActionScope.element(text: .readOnly, controls: [PointControl(id: 1, kind: .textField, label: "Comment")], listCut: true)
        #expect(throws: ActionReplyError.controlListCut) {
            try ActionReply.plan(in: typeIntoOne, scope: cutList, picture: nil).steps
        }

        // A type, then a replace, gives lateReplace(step: 2).
        let editableForm = ActionScope.element(text: .replaceable, controls: [sendButton, commentField], listCut: false)
        let typeThenReplace = #"<wield_actions>[{"action":"type","text":"Hi"},{"action":"replace","text":"Hello"}]</wield_actions>"#
        let late = #expect(throws: ActionReplyError.lateReplace(step: 2)) {
            try ActionReply.plan(in: typeThenReplace, scope: editableForm, picture: nil).steps
        }
        #expect(late?.errorDescription == "Step 2 replaces text after an earlier step changed text, and Wield allows one replace, before any typing.")

        // A replace then a type, and a press then a type, are accepted.
        let replaceThenType = #"<wield_actions>[{"action":"replace","text":"Hello"},{"action":"type","text":"Hi"}]</wield_actions>"#
        #expect(try ActionReply.plan(in: replaceThenType, scope: editableForm, picture: nil).steps == [.replace(text: "Hello"), .type(text: "Hi", control: nil)])
        let pressThenType = #"<wield_actions>[{"action":"press","control":1},{"action":"type","text":"Hi"}]</wield_actions>"#
        #expect(try ActionReply.plan(in: pressThenType, scope: form, picture: nil).steps == [.press(control: 1), .type(text: "Hi", control: nil)])
    }
}
