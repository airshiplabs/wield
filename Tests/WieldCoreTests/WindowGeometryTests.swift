import Foundation
import Testing
@testable import WieldCore

@Suite struct WindowGeometryTests {
    let screen = CGRect(x: -801, y: 40, width: 801, height: 601)
    let current = CGRect(x: -700, y: 40, width: 301, height: 201)

    @Test func topLeftFramesPartitionOddDisplays() {
        let cases: [(RuleRouter.Layout, CGRect)] = [
            (.leftHalf, CGRect(x: -801, y: 40, width: 400, height: 601)),
            (.rightHalf, CGRect(x: -401, y: 40, width: 401, height: 601)),
            (.topHalf, CGRect(x: -801, y: 40, width: 801, height: 300)),
            (.bottomHalf, CGRect(x: -801, y: 340, width: 801, height: 301)),
            (.center, CGRect(x: -551, y: 240, width: 301, height: 201)),
            (.fill, screen), (.maximize, screen)
        ]
        for (layout, expected) in cases {
            #expect(WindowGeometry.target(layout, visibleFrame: screen, currentFrame: current) == expected)
        }
        #expect(WindowGeometry.target(.center, visibleFrame: screen, currentFrame: screen.insetBy(dx: -20, dy: -30)) == screen)
        #expect(WindowGeometry.target(.restore, visibleFrame: screen, currentFrame: current) == nil)
        for invalid in [CGRect.zero, .infinite, .null, CGRect(x: 0, y: 0, width: -1, height: 2)] {
            #expect(WindowGeometry.target(.fill, visibleFrame: invalid, currentFrame: current) == nil)
            #expect(WindowGeometry.target(.center, visibleFrame: screen, currentFrame: invalid) == nil)
        }
    }

    @Test func allowOnePointOfEdgeRounding() {
        #expect(WindowGeometry.matches(current.offsetBy(dx: 1, dy: -1), target: current))
        #expect(!WindowGeometry.matches(current.offsetBy(dx: 1.5, dy: 0), target: current))
        var resized = current
        resized.size.height -= 2
        #expect(!WindowGeometry.matches(resized, target: current))
        #expect(!WindowGeometry.matches(.null, target: .null))
    }

    @Test func restoreDiscardsFramesOnDisconnectedDisplays() {
        var history = WindowGeometry()
        let disconnected = current.offsetBy(dx: 1600, dy: 0)
        history.record(disconnected)
        history.record(current)
        history.record(disconnected)
        history.record(disconnected)
        #expect(history.restore(on: [screen]) == current)
        #expect(history.restore(on: [screen]) == nil)
        #expect(history.restore() == nil)
    }

    @Test func boundedRestoreIsLastInFirstOut() {
        var history = WindowGeometry()
        for index in 0...WindowGeometry.limit { history.record(current.offsetBy(dx: CGFloat(index), dy: 0)) }
        history.record(.zero)
        for index in (1...WindowGeometry.limit).reversed() {
            #expect(history.restore() == current.offsetBy(dx: CGFloat(index), dy: 0))
        }
        #expect(history.restore() == nil)
    }
}
