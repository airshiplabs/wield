import CoreGraphics
import Testing
@testable import WieldCore

@Suite struct ScreenGeometryTests {
    @Test func topLeftRectBecomesBottomLeftRect() {
        let topLeft = CGRect(x: 100, y: 50, width: 200, height: 30)
        let bottomLeft = ScreenGeometry.flipped(topLeft, primaryScreenHeight: 1000)
        #expect(bottomLeft == CGRect(x: 100, y: 920, width: 200, height: 30))
    }

    @Test func flippingTwiceReturnsTheOriginal() {
        let rect = CGRect(x: -1440, y: -200, width: 320, height: 48)
        let roundTrip = ScreenGeometry.flipped(
            ScreenGeometry.flipped(rect, primaryScreenHeight: 1117),
            primaryScreenHeight: 1117
        )
        #expect(roundTrip == rect)
    }

    @Test func wrappedTextFrameEnclosesTheSiblingItWrapsAround() {
        let wrappedText = CGRect(x: 80, y: 100, width: 600, height: 48)
        let inlineCode = CGRect(x: 200, y: 102, width: 70, height: 20)
        let listMarker = CGRect(x: 60, y: 102, width: 12, height: 20)
        #expect(ScreenGeometry.wrapsAround(wrappedText, siblings: [listMarker, inlineCode]))
        #expect(!ScreenGeometry.wrapsAround(wrappedText, siblings: [listMarker]))
        #expect(!ScreenGeometry.wrapsAround(wrappedText, siblings: []))
    }

    @Test func oneLineLabelOverlappingAnotherLabelDoesNotWrapAroundIt() {
        let label = CGRect(x: 20, y: 300, width: 85, height: 16)
        let overlappingLabel = CGRect(x: 20, y: 300, width: 54, height: 16)
        #expect(!ScreenGeometry.wrapsAround(label, siblings: [overlappingLabel]))
    }

    @Test func pointOnADisplayAboveThePrimaryHasNegativeTopLeftY() {
        let appKitPoint = CGPoint(x: 10, y: 1500)
        let topLeft = ScreenGeometry.flipped(appKitPoint, primaryScreenHeight: 1000)
        #expect(topLeft == CGPoint(x: 10, y: -500))
    }
}

extension ScreenGeometryTests {
    @Test func marksUseGlobalPointsAcrossDisplays() {
        let mark = CGRect(x: 0.25, y: 0.5, width: 0.25, height: 0.1)
        let capture = CGRect(x: -800, y: 100, width: 800, height: 600)
        #expect(ScreenGeometry.annotation(mark, capture: capture, primaryHeight: 900)
                == CGRect(x: -600, y: 440, width: 200, height: 60))
        let split = ScreenGeometry.annotation(mark, capture: capture.offsetBy(dx: 500, dy: -600), primaryHeight: 900)
        #expect(split == CGRect(x: -100, y: 1040, width: 200, height: 60))
        let left = split.intersection(CGRect(x: -800, y: 900, width: 800, height: 600))
        let right = split.intersection(CGRect(x: 0, y: 900, width: 800, height: 600))
        #expect(left.width == 100 && right.width == 100)
        #expect(left.width * 1 + right.width * 2 == 300)
    }

    @Test func labelsAvoidBarAndEarlierLabels() {
        let target = CGRect(x: 100, y: 100, width: 40, height: 40)
        let size = CGSize(width: 80, height: 24)
        let visible = CGRect(x: 0, y: 0, width: 300, height: 300)
        let above = CGRect(x: 80, y: 148, width: 80, height: 24)
        #expect(ScreenGeometry.labelFrame(size: size, target: target, visible: visible, obstacles: []) == above)
        #expect(ScreenGeometry.labelFrame(size: size, target: target, visible: visible, obstacles: [above])?.maxY == 92)
        #expect(ScreenGeometry.labelFrame(size: size, target: target, visible: visible, obstacles: [visible]) == nil)
    }
}
