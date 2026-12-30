import Carbon.HIToolbox
import Foundation
import Testing
@testable import WieldCore

@Suite struct WriteVerdictTests {
    // Slice 1
    @Test func acceptsOnlyTheApprovedChangeToTheWholeField() {
        // A replace inside the value, an empty field filled, and an insert at a cursor give applied.
        #expect(WriteVerdict.compare(before: "teh cat sat", after: "the cat sat", write: NSRange(location: 0, length: 3), text: "the") == .applied)
        #expect(WriteVerdict.compare(before: "", after: "Hello", write: NSRange(location: 0, length: 0), text: "Hello") == .applied)
        #expect(WriteVerdict.compare(before: "Hi there", after: "Hi, there", write: NSRange(location: 2, length: 0), text: ",") == .applied)

        // No change gives unchanged.
        #expect(WriteVerdict.compare(before: "teh cat sat", after: "teh cat sat", write: NSRange(location: 0, length: 3), text: "the") == .unchanged)

        // A change outside the write range gives unexpected.
        #expect(WriteVerdict.compare(before: "teh cat sat", after: "the cat sit", write: NSRange(location: 0, length: 3), text: "the") == .unexpected)

        // CRLF turned into LF outside the range gives unexpected.
        #expect(WriteVerdict.compare(before: "teh cat\r\nsat", after: "the cat\nsat", write: NSRange(location: 0, length: 3), text: "the") == .unexpected)

        // The new text stored as e plus U+0301 where Wield wrote U+00E9 gives unexpected,
        // though Swift String == calls them equal.
        #expect(WriteVerdict.compare(before: "cafe ok", after: "cafe\u{301} ok", write: NSRange(location: 0, length: 4), text: "caf\u{E9}") == .unexpected)

        // U+00A0 where Wield wrote a space gives applied.
        #expect(WriteVerdict.compare(before: "teh cat", after: "the\u{A0}big cat", write: NSRange(location: 0, length: 3), text: "the big") == .applied)
    }
}

@Suite struct EditRangeTests {
    // Slice 2
    @Test func paragraphCoversTheWholeParagraphAroundThePointer() {
        // A 3,000-unit paragraph, pointer near its first line, read starting at a non-zero
        // textStart: .range with the full length, in value offsets.
        // Value: "Intro.\n" (0..<7), 3,000 units of paragraph (7..<3007), "\nOutro." (3007..<3014).
        let paragraph = String(repeating: "w", count: 3_000)
        let readFromTwo = "tro.\n" + paragraph + "\nOutro."
        #expect(EditRange.paragraph(around: 10, in: readFromTwo, textStart: 2, valueLength: 3_014) == .range(NSRange(location: 7, length: 3_000)))

        // A paragraph that reaches a read edge inside the value: .cut with the part inside the read.
        // Value: 3,000 units of paragraph (0..<3000), then "\nNext." (3000..<3006). The read starts at 1,000.
        let readFromThousand = String(repeating: "w", count: 2_000) + "\nNext."
        #expect(EditRange.paragraph(around: 1_500, in: readFromThousand, textStart: 1_000, valueLength: 3_006) == .cut(NSRange(location: 1_000, length: 2_000)))

        // A paragraph that reaches the start or the end of the value: .range.
        // Value: "First.\nSecond." (14 units).
        #expect(EditRange.paragraph(around: 2, in: "First.\nSec", textStart: 0, valueLength: 14) == .range(NSRange(location: 0, length: 6)))
        #expect(EditRange.paragraph(around: 10, in: ".\nSecond.", textStart: 5, valueLength: 14) == .range(NSRange(location: 7, length: 7)))

        // A line end of \n, \r\n, or U+2029 is left out of the range.
        #expect(EditRange.paragraph(around: 1, in: "One.\nTwo.", textStart: 0, valueLength: 9) == .range(NSRange(location: 0, length: 4)))
        #expect(EditRange.paragraph(around: 1, in: "One.\r\nTwo.", textStart: 0, valueLength: 10) == .range(NSRange(location: 0, length: 4)))
        #expect(EditRange.paragraph(around: 1, in: "One.\u{2029}Two.", textStart: 0, valueLength: 9) == .range(NSRange(location: 0, length: 4)))

        // An emoji before the pointer: offsets count UTF-16 units.
        // Value: two emoji (4 units), "\n", then "Hi there." at 5..<14.
        #expect(EditRange.paragraph(around: 6, in: "\u{1F600}\u{1F600}\nHi there.", textStart: 0, valueLength: 14) == .range(NSRange(location: 5, length: 9)))
    }

    // Slice 6
    @Test func afterWriteFollowsTheTextWieldWrote() {
        let edit = NSRange(location: 10, length: 5)

        // A replace gives the range of the new text.
        #expect(EditRange.afterWrite(edit: edit, write: edit, newLength: 8) == NSRange(location: 10, length: 8))

        // An insert before the range shifts it.
        #expect(EditRange.afterWrite(edit: edit, write: NSRange(location: 3, length: 0), newLength: 4) == NSRange(location: 14, length: 5))

        // An insert inside the range or at either end grows it.
        #expect(EditRange.afterWrite(edit: edit, write: NSRange(location: 12, length: 0), newLength: 4) == NSRange(location: 10, length: 9))
        #expect(EditRange.afterWrite(edit: edit, write: NSRange(location: 10, length: 0), newLength: 4) == NSRange(location: 10, length: 9))
        #expect(EditRange.afterWrite(edit: edit, write: NSRange(location: 15, length: 0), newLength: 4) == NSRange(location: 10, length: 9))

        // An insert after the range leaves it.
        #expect(EditRange.afterWrite(edit: edit, write: NSRange(location: 20, length: 0), newLength: 4) == edit)
    }
}

@Suite struct ActionWordingTests {
    // Slice 2
    @Test func replaceLineShowsTheStartOfTheReplacedText() {
        // A short replaced text reads `Replace "<text>" in TextEdit with:`.
        #expect(ActionStep.replace(text: "The results are ready.").wording(controls: [], appName: "TextEdit", replacing: "The results is ready.")
            == "Replace \"The results is ready.\" in TextEdit with:")

        // A replaced text over 48 characters shows its first 47 and "…".
        let long = "This paragraph explains why the quarterly numbers moved so much."
        #expect(ActionStep.replace(text: "Shorter.").wording(controls: [], appName: "TextEdit", replacing: long)
            == "Replace \"This paragraph explains why the quarterly numbe…\" in TextEdit with:")

        // An empty replacement reads `Delete "<start>" in TextEdit.`
        // The whitespace rule stays with TextFlatteningTests.snippetIsOneLine.
        #expect(ActionStep.replace(text: "").wording(controls: [], appName: "TextEdit", replacing: "The results is ready.")
            == "Delete \"The results is ready.\" in TextEdit.")
    }

    // Slice 3: one row per Kind, with the noun from the design table. The nine nouns are distinct.
    @Test(arguments: [
        (PointControl.Kind.button, "button"),
        (.link, "link"),
        (.checkBox, "checkbox"),
        (.radioButton, "radio button"),
        (.popUpButton, "pop-up button"),
        (.menuButton, "menu button"),
        (.textField, "text field"),
        (.textArea, "text area"),
        (.comboBox, "combo box"),
    ])
    func pressLineNamesTheControlByItsKindAndLabel(kind: PointControl.Kind, noun: String) {
        let control = PointControl(id: 1, kind: kind, label: "Reply")
        #expect(ActionStep.press(control: 1).wording(controls: [control], appName: "Safari", replacing: nil)
            == "Click the \(noun) \"Reply\".")
    }

    // Slice 5
    @Test func typeLineNamesWhereTheTextGoes() {
        // A listed text field reads `Add this text at the cursor in the text field "Comment":`.
        let comment = PointControl(id: 2, kind: .textField, label: "Comment")
        #expect(ActionStep.type(text: "Looks good", control: 2).wording(controls: [PointControl(id: 1, kind: .button, label: "Send"), comment], appName: "Safari", replacing: nil)
            == "Add this text at the cursor in the text field \"Comment\":")

        // No control reads `Add this text at the cursor in the field with focus in Mail:`.
        #expect(ActionStep.type(text: "Thanks!", control: nil).wording(controls: [], appName: "Mail", replacing: nil)
            == "Add this text at the cursor in the field with focus in Mail:")
    }
}

@Suite struct ActionKeyTests {
    @Test(arguments: [
        (ActionKey.return, kVK_Return),
        (.tab, kVK_Tab),
        (.delete, kVK_Delete),
        (.forwardDelete, kVK_ForwardDelete),
        (.space, kVK_Space),
        (.up, kVK_UpArrow),
        (.down, kVK_DownArrow),
        (.left, kVK_LeftArrow),
        (.right, kVK_RightArrow),
        (.pageUp, kVK_PageUp),
        (.pageDown, kVK_PageDown),
        (.home, kVK_Home),
        (.end, kVK_End),
    ])
    func eachKeyPostsItsMacOSKeyCode(key: ActionKey, carbonCode: Int) {
        #expect(key.keyCode == UInt16(carbonCode))
    }
}

/// Whether the chat panel draws a bubble for an assistant reply: only when text shows once
/// the action blocks are gone. A reply of steps alone shows its step card and no bubble.
@Suite struct VisibleTextTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let reply: String
        let hasText: Bool
    }

    static let rows: [Row] = [
        Row(testDescription: "a reply of one block alone has no text",
            reply: #"<wield_actions>[{"action":"look"}]</wield_actions>"#, hasText: false),
        Row(testDescription: "a block in a code fence with blank lines around it has no text",
            reply: "\n```\n<wield_actions>[{\"action\":\"look\"}]</wield_actions>\n```\n\n", hasText: false),
        Row(testDescription: "a reply cut at an open tag with nothing before it has no text",
            reply: #"<wield_actions>[{"action":"#, hasText: false),
        Row(testDescription: "text before a block is text",
            reply: #"Opening it.<wield_actions>[{"action":"look"}]</wield_actions>"#, hasText: true),
        Row(testDescription: "a reply with no block is text", reply: "It means the build failed.", hasText: true),
    ]

    @Test(arguments: rows)
    func aReplyHasTextOnlyWhenTextShowsWithoutItsBlocks(_ row: Row) {
        #expect(ActionReply.hasVisibleText(row.reply) == row.hasText)
    }
}
