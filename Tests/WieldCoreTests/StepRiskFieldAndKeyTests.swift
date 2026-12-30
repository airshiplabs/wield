import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

extension StepRiskTests {
    /// A typeAt types only once the field that has the keyboard after its click is the field the
    /// gate judged: the same element, or a read of it equal in every field.
    @Test func aTypeAtTypesOnlyIntoTheFieldTheGateJudged() {
        let judged = Self.textArea
        #expect(judged.isJudgedField(Self.textArea, sameElement: false))
        #expect(!judged.isJudgedField(nil, sameElement: true))
        #expect(!judged.isJudgedField(Self.control(.textArea, "Notes", takesText: true), sameElement: true))
        #expect(!judged.isJudgedField(Self.control(.textArea, "Notes", takesText: true), sameElement: false))
        #expect(!judged.isJudgedField(
            StepTarget(appPID: 501, appName: "Editor", kind: .textArea, label: "Message", isSecure: false, takesText: true,
                       frame: Self.spot.offsetBy(dx: 0, dy: 30), place: .native),
            sameElement: false
        ))
        #expect(!judged.isJudgedField(Self.textField, sameElement: false))
        #expect(!judged.isJudgedField(nil, sameElement: false))
    }

    /// A typeAt at a target that read as a text field types only into the field the gate judged.
    @Test func aTypeAtAtATextFieldKeepsTheJudgedFieldRule() {
        let judged = Self.textArea
        #expect(judged.typeAtMayType(into: Self.textArea, sameElement: false, at: Self.point))
        #expect(!judged.typeAtMayType(into: nil, sameElement: true, at: Self.point))
        #expect(!judged.typeAtMayType(into: Self.control(.textArea, "Notes", takesText: true), sameElement: false, at: Self.point))
        #expect(!judged.typeAtMayType(into: nil, sameElement: false, at: Self.point))
    }

    @Test func typingAllowsFrameGrowthOnlyForTheSameField() {
        func grown(secure: Bool = false, label: String = "Message") -> StepTarget {
            StepTarget(appPID: Self.editorPID, appName: "Editor", kind: .textArea, label: label,
                       isSecure: secure, takesText: true, frame: Self.spot.insetBy(dx: -1, dy: -1), place: .native)
        }
        let judged = Self.textArea
        #expect(judged.typeAtMayType(into: grown(), sameElement: true, at: Self.point))
        #expect(!judged.typeAtMayType(into: grown(), sameElement: false, at: Self.point))
        #expect(!judged.typeAtMayType(into: grown(secure: true), sameElement: true, at: Self.point))
        #expect(!judged.typeAtMayType(into: grown(label: "Subject"), sameElement: true, at: Self.point))
    }

    /// The user approved the ask that Wield cannot tell the point is a text field, such as a label
    /// that turns into a field on a click. After the click, the field that got the keyboard takes
    /// the text when it holds the point, in the same app and place, takes text, and is no
    /// password field.
    @Test func anApprovedTypeAtAtATargetThatIsNoTextFieldTypesIntoTheFieldTheClickFocused() {
        let page = "https://mail.example/compose"
        func target(_ kind: PointControl.Kind?, takesText: Bool, isSecure: Bool = false, pid: Int32 = Self.editorPID,
                    frame: CGRect = Self.spot, place: StepTarget.Place = .web(page: page)) -> StepTarget {
            StepTarget(appPID: pid, appName: "Editor", kind: kind, label: nil, isSecure: isSecure, takesText: takesText, frame: frame,
                       place: place)
        }
        let webArea = target(nil, takesText: false, frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        let field = target(.textField, takesText: true)
        #expect(webArea.typeAtMayType(into: field, sameElement: false, at: Self.point))
        #expect(webArea.typeAtMayType(into: target(nil, takesText: true), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: nil, sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: field, sameElement: false, at: CGPoint(x: 700, y: 500)))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: true, frame: Self.spot.offsetBy(dx: 0, dy: 30)),
                                       sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: true, pid: 600), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: true, place: .web(page: "https://evil.example/")),
                                       sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: true, place: .native), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: false), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: target(.textField, takesText: true, isSecure: true), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: Self.unread(), sameElement: false, at: Self.point))
        #expect(!webArea.typeAtMayType(into: nil, sameElement: true, at: Self.point))
        let noAddress = target(nil, takesText: false, place: .web(page: nil))
        #expect(!noAddress.typeAtMayType(into: target(.textField, takesText: true, place: .web(page: nil)), sameElement: false,
                                         at: Self.point))
        // Every about:blank and about:srcdoc frame has the same address, whatever page holds
        // it, so the address cannot tell that the field is on the same page.
        for frame in ["about:blank", "about:srcdoc", "ABOUT:blank"] {
            let aboutFrame = target(nil, takesText: false, place: .web(page: frame))
            #expect(!aboutFrame.typeAtMayType(into: target(.textField, takesText: true, place: .web(page: frame)), sameElement: false,
                                              at: Self.point))
        }
        let unplaced = target(nil, takesText: false, place: .unread)
        #expect(!unplaced.typeAtMayType(into: target(.textField, takesText: true, place: .unread), sameElement: false, at: Self.point))
        let label = target(nil, takesText: false, place: .native)
        #expect(label.typeAtMayType(into: target(.textField, takesText: true, place: .native), sameElement: false, at: Self.point))
    }

    private static func unread() -> StepTarget { .unread(appPID: editorPID, appName: "Editor") }

    @Test func aTargetWithNoFrameIsUnreadWhateverPlaceItWasGiven() {
        let target = StepTarget(
            appPID: Self.editorPID, appName: "Editor", kind: .textField, label: "Subject", isSecure: false, takesText: true, frame: nil,
            place: .native
        )
        #expect(target.place == .unread)
    }

    @Test(arguments: otherAppRows)
    func aStepInAnAppTheModelDidNotSeeAsks(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    static let controlCharacterAsk = StepRisk.Verdict.ask(
        reason: "The text holds a control character, which can act as a key such as Return or Delete."
    )

    static let controlCharacterRows: [RiskRow] = [
        RiskRow("a typeAt whose text has U+0003, which AppKit maps to insertNewline:, asks",
                .typeAt(text: "hi\u{3}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has U+0008, which AppKit maps to deleteBackward:, asks",
                .typeAt(text: "hi\u{8}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has U+007F, which AppKit maps to deleteBackward:, asks",
                .typeAt(text: "hi\u{7F}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has U+001B, which AppKit maps to cancelOperation:, asks",
                .typeAt(text: "\u{1B}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has a tab, which moves the keyboard to another field, asks",
                .typeAt(text: "a\tb", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has U+F728, the forward delete function key, asks",
                .typeAt(text: "hi\u{F728}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has U+F739, which AppKit maps to delete:, asks",
                .typeAt(text: "\u{F739}", at: point), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a type into a control whose text has U+0003 asks",
                .type(text: "hi\u{3}", control: 1), at: textField, gives: .verdict(controlCharacterAsk)),
        RiskRow("a type at the focused field whose text has U+0008 asks",
                .type(text: "hi\u{8}", control: nil), at: textArea, gives: .verdict(controlCharacterAsk)),
        RiskRow("a typeAt whose text has a joined emoji runs, because U+200D is no key",
                .typeAt(text: "👩\u{200D}💻", at: point), at: textArea, gives: .verdict(.run)),
    ]

    @Test(arguments: controlCharacterRows)
    func typedTextThatCanActAsAKeyAsks(_ row: RiskRow) {
        let verdict = StepRisk.verdict(
            for: row.step, target: row.target, ownPID: Self.ownPID, markedByModel: row.marked, formChangedThisTask: false, heldShortcuts: row.held,
            pointedPID: row.pointed, approvedWebFields: [], approvedPages: []
        )
        #expect(row.expected.isMet(by: verdict), "expected \(row.expected), got \(verdict)")
    }

    /// Reads the bindings macOS itself ships, so a character AppKit maps to a command that this
    /// file does not list still fails the test.
    @Test func everyCharacterThatAppKitBindsToACommandAsksWhenTyped() throws {
        let url = URL(fileURLWithPath: "/System/Library/Frameworks/AppKit.framework/Resources/StandardKeyBinding.dict")
        let bindings = try #require(NSDictionary(contentsOf: url) as? [String: Any])
        let modifierPrefixes: Set<Character> = ["^", "~", "@", "$", "#"]
        let commandKeys = bindings.compactMap { key, command -> String? in
            guard let first = key.first, !modifierPrefixes.contains(first), command as? String != "noop:" else { return nil }
            return key
        }
        #expect(commandKeys.count > 10, "found only \(commandKeys.count) bound keys in \(url.path)")
        for key in commandKeys {
            let verdict = StepRisk.verdict(
                for: .typeAt(text: "hi\(key)", at: Self.point), target: Self.textArea, ownPID: Self.ownPID, markedByModel: false,
                formChangedThisTask: false, heldShortcuts: [], pointedPID: Self.editorPID, approvedWebFields: [], approvedPages: []
            )
            let scalars = key.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
            #expect(verdict != .run, "typing \(scalars), bound to \(bindings[key] ?? ""), runs with no ask")
        }
    }
}
