import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

@Suite struct TextFlatteningTests {
    @Test func dropsEmptyAndConsecutiveDuplicateFragments() {
        let flat = TextFlattening.flatten(["  Budget ", "", "Budget", "11 AM", "Budget"], limit: 100)
        #expect(flat == "Budget\n11 AM\nBudget")
    }

    @Test func nothingReadableGivesNil() {
        #expect(TextFlattening.flatten(["", "  \n"], limit: 100) == nil)
    }

    @Test func longTextIsCutToTheLimitWithAnEllipsis() {
        let flat = TextFlattening.flatten([String(repeating: "a", count: 50)], limit: 10)
        #expect(flat == String(repeating: "a", count: 9) + "…")
    }

    @Test func listMarkersHaveNoWords() {
        #expect(!TextFlattening.hasWords("•"))
        #expect(!TextFlattening.hasWords(" - "))
        #expect(TextFlattening.hasWords("• Buy milk"))
        #expect(TextFlattening.hasWords("3"))
    }

    @Test func snippetJoinsFragmentsAndDropsTheLeadingMarker() {
        let item = ["• ", "focusedSelection()", " in ", "ElementReader.swift", " reads it", "."]
        #expect(
            TextFlattening.snippet(joining: item, limit: 80)
                == "focusedSelection() in ElementReader.swift reads it."
        )
        #expect(TextFlattening.snippet(joining: ["Save", "Cancel"], limit: 80) == "Save Cancel")
        #expect(TextFlattening.snippet(joining: ["- ", "Ignore it", ": as before"], limit: 12) == "Ignore it: …")
        #expect(TextFlattening.snippet(joining: ["1. ", "Ignore it"], limit: 80) == "1. Ignore it")
    }

    @Test func snippetOfOnlyAMarkerIsTheMarker() {
        #expect(TextFlattening.snippet(joining: ["• "], limit: 80) == "•")
        #expect(TextFlattening.snippet(joining: [" ", ""], limit: 80) == nil)
    }

    @Test func snippetIsOneLine() {
        #expect(TextFlattening.snippet("can you\n  find   somewhere", limit: 40) == "can you find somewhere")
        #expect(TextFlattening.snippet("abcdefghij", limit: 5) == "abcd…")
    }

    // Slice 2 of docs/plans/2026-12-14-computer-control-actions.
    @Test func trimmedRangeMovesTheStartInUTF16Units() {
        // Leading spaces.
        let spaces = TextFlattening.trimmedRange("  Hello", location: 10)
        #expect(spaces.location == 12)
        #expect(spaces.text == "Hello")

        // A leading \r\n, which is one Character and two UTF-16 units.
        let crlf = TextFlattening.trimmedRange("\r\nHello", location: 10)
        #expect(crlf.location == 12)
        #expect(crlf.text == "Hello")

        // Trailing whitespace only.
        let trailing = TextFlattening.trimmedRange("Hello  \n", location: 10)
        #expect(trailing.location == 10)
        #expect(trailing.text == "Hello")

        // No whitespace.
        let bare = TextFlattening.trimmedRange("Hello", location: 10)
        #expect(bare.location == 10)
        #expect(bare.text == "Hello")

        // Whitespace only: an empty range at either end of the input, never at a Character count.
        // "\r\n\r\n" is two Characters and four UTF-16 units.
        let blank = TextFlattening.trimmedRange("\r\n\r\n", location: 10)
        #expect(blank.text == "")
        #expect(blank.location == 10 || blank.location == 14)
    }
}

@Suite struct PanelPlacementTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let panel = CGSize(width: 400, height: 60)

    @Test func goesBelowTheAnchorWhenThereIsRoom() {
        let anchor = CGRect(x: 500, y: 600, width: 100, height: 20)
        let side = PanelPlacement.side(tallestPanelHeight: 400, anchor: anchor, visibleFrame: screen)
        let frame = PanelPlacement.frame(panelSize: panel, anchor: anchor, visibleFrame: screen, side: side)
        #expect(side == .below)
        #expect(frame == CGRect(x: 500, y: 532, width: 400, height: 60))
    }

    @Test func flipsAboveWhenTheAnchorIsNearTheBottom() {
        let anchor = CGRect(x: 500, y: 100, width: 100, height: 20)
        let side = PanelPlacement.side(tallestPanelHeight: 400, anchor: anchor, visibleFrame: screen)
        let frame = PanelPlacement.frame(panelSize: panel, anchor: anchor, visibleFrame: screen, side: side)
        #expect(side == .above)
        #expect(frame.minY == 128)
    }

    @Test func staysInsideTheScreenAtTheRightEdge() {
        let anchor = CGRect(x: 1400, y: 600, width: 30, height: 20)
        let frame = PanelPlacement.frame(panelSize: panel, anchor: anchor, visibleFrame: screen, side: .below)
        #expect(frame.maxX == 1432)
    }

    @Test func staysInsideAScreenLeftOfThePrimary() {
        let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
        let anchor = CGRect(x: -1950, y: 500, width: 100, height: 20)
        let frame = PanelPlacement.frame(panelSize: panel, anchor: anchor, visibleFrame: left, side: .below)
        #expect(frame.minX == -1912)
    }

    @Test func aPanelTallerThanTheRoomIsClampedToTheScreen() {
        let anchor = CGRect(x: 500, y: 450, width: 100, height: 20)
        let tall = CGSize(width: 400, height: 500)
        let frame = PanelPlacement.frame(panelSize: tall, anchor: anchor, visibleFrame: screen, side: .below)
        #expect(frame.minY == 8)
    }
}
