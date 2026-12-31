import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

struct MCPApprovalWindowTests {
    let windowA = MCPPolicy.Window(pid: 7, id: 11, bounds: CGRect(x: 0, y: 0, width: 200, height: 120))
    let windowB = MCPPolicy.Window(pid: 7, id: 22, bounds: CGRect(x: 40, y: 40, width: 200, height: 120))

    @Test func ordinaryStepAfterLookingAtAnotherWindowAsksAgain() {
        var grant: MCPPolicy.Grant? = MCPPolicy.Grant(window: windowA, start: 0)
        let approved = grant?.use(window: windowA, now: 1)
        #expect(approved == true)
        grant = MCPPolicy.grant(afterLook: grant, keep: false, captured: windowB)
        #expect(grant == nil)
        let reused = grant?.use(window: windowB, now: 2) == true
        #expect(reused == false)
    }

    @Test func ordinaryStepInAnotherWindowOfTheSameAppAsksAgain() {
        var grant = MCPPolicy.Grant(window: windowA, start: 0)
        let approved = grant.use(window: windowA, now: 1)
        #expect(approved == true)
        let otherWindow = grant.use(window: windowB, now: 2)
        #expect(otherWindow == false)
    }

    @Test func refreshFromWindowAToWindowBClearsGrantAndNextOrdinaryStepAsksAgain() {
        var grant: MCPPolicy.Grant? = MCPPolicy.Grant(window: windowA, start: 0)
        let approved = grant?.use(window: windowA, now: 1)
        #expect(approved == true)
        grant = MCPPolicy.grant(afterLook: grant, keep: true, captured: windowB)
        #expect(grant == nil)
        let reused = grant?.use(window: windowB, now: 2) == true
        #expect(reused == false)
        let original = grant?.use(window: windowA, now: 2) == true
        #expect(original == false)
    }

    @Test func lookWithNoCapturedViewRequiresApprovalAgain() {
        var grant: MCPPolicy.Grant? = MCPPolicy.Grant(window: windowA, start: 0)
        let approved = grant?.use(window: windowA, now: 1)
        #expect(approved == true)
        grant = MCPPolicy.grant(afterLook: grant, keep: false, captured: windowA)
        #expect(grant == nil)
        let reused = grant?.use(window: windowA, now: 2) == true
        #expect(reused == false)
    }

    @Test func leftoverGrantCannotApproveAnotherWindow() {
        var grant = MCPPolicy.Grant(window: windowA, start: 0)
        let otherWindow = grant.use(window: windowB, now: 1)
        #expect(otherWindow == false)
        let original = grant.use(window: windowA, now: 1)
        #expect(original == true)
    }

    @Test func sameWindowKeepsOrdinaryApprovalUntilTenSteps() {
        var grant: MCPPolicy.Grant? = MCPPolicy.Grant(window: windowA, start: 0)
        for _ in 1...10 {
            let permitted = grant?.use(window: windowA, now: 1)
            #expect(permitted == true)
            grant = MCPPolicy.grant(afterLook: grant, keep: true, captured: windowA)
        }
        let spent = grant?.use(window: windowA, now: 2)
        #expect(spent == false)
    }

    @Test func sameWindowKeepsOrdinaryApprovalUntilFiveMinutes() {
        var grant = MCPPolicy.Grant(window: windowA, start: 0)
        let before = grant.use(window: windowA, now: 299)
        #expect(before == true)
        var later = MCPPolicy.Grant(window: windowA, start: 0)
        let expired = later.use(window: windowA, now: 300)
        #expect(expired == false)
        var kept = MCPPolicy.grant(afterLook: later, keep: true, captured: windowA)
        let afterLook = kept?.use(window: windowA, now: 300)
        #expect(afterLook == false)
    }
}
