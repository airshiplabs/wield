import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

extension TaskLoopTests {
    static func field(_ label: String, inWebArea: Bool) -> StepTarget {
        StepTarget(
            appPID: 501, appName: "Safari", bundleIdentifier: "com.apple.Safari", kind: .textField, label: label, isSecure: false, takesText: true,
            frame: CGRect(x: 10, y: 10, width: 200, height: 24), place: inWebArea ? .web(page: page) : .native
        )
    }

    static let search = field("Search", inWebArea: true)
    static let point = CGPoint(x: 20, y: 20)

    @Test func aNewTaskHasNoApprovedWebFields() {
        #expect(TaskLoop().approvedWebFields.isEmpty)
    }

    @discardableResult
    static func verdict(_ loop: inout TaskLoop, entering step: ActionStep, at target: StepTarget, marked: Bool = false) -> StepRisk.Verdict {
        loop.judge(step, target: target, reread: target, ownPID: 77, pointedPID: 501, markedByModel: marked, heldShortcuts: [])
    }

    @Test func aTextStepThatRanIntoAWebFieldApprovesNoField() {
        var loop = TaskLoop()
        loop.stepTaken(.typeAt(text: "a", at: Self.point), target: Self.search)
        loop.stepTaken(.type(text: "b", control: nil), target: Self.field("Comment", inWebArea: true))
        loop.stepTaken(.replace(text: "c"), target: Self.field("Body", inWebArea: true))
        #expect(loop.approvedWebFields.isEmpty)
        #expect(Self.verdict(&loop, entering: .typeAt(text: "d", at: Self.point), at: Self.search) != .run)
    }

    @Test func approvingAFieldAskApprovesThatFieldForLaterText() throws {
        var loop = TaskLoop()
        Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: Self.search)
        #expect(loop.approve(reread: Self.search, reuse: true) != nil)
        #expect(loop.approvedWebFields == [try #require(Self.search.webField)])
        #expect(Self.verdict(&loop, entering: .type(text: "b", control: nil), at: Self.search) == .run)
    }

    @Test func aFieldIsKeptOnce() throws {
        var loop = TaskLoop()
        Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: Self.search)
        #expect(loop.approve(reread: Self.search, reuse: true) != nil)
        #expect(loop.approve(reread: Self.search, reuse: true) == nil)
        #expect(loop.approvedWebFields == [try #require(Self.search.webField)])
    }

    @Test func approvingAnotherAskOnAWebFieldApprovesNoField() {
        var loop = TaskLoop()
        let asked = Self.verdict(&loop, entering: .typeAt(text: "a\n", at: Self.point), at: Self.search)
        #expect(asked == .ask(reason: "The text ends a line, which can send or submit."))
        #expect(loop.approve(reread: Self.search, reuse: true) != nil)
        #expect(loop.approvedWebFields.isEmpty)
    }

    @Test func approvingAMarkedTextStepApprovesNoField() {
        var loop = TaskLoop()
        Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: Self.search, marked: true)
        #expect(loop.approve(reread: Self.search, reuse: true) != nil)
        #expect(loop.approvedWebFields.isEmpty)
    }

    @Test func approvingAFieldAskOnAPageWithNoAddressApprovesNothing() {
        var loop = TaskLoop()
        let onNoPage = StepTarget(
            appPID: 501, appName: "Safari", kind: .textField, label: "Search", isSecure: false, takesText: true,
            frame: CGRect(x: 10, y: 10, width: 200, height: 24), place: .web(page: nil)
        )
        Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: onNoPage)
        #expect(loop.approve(reread: onNoPage, reuse: true) != nil)
        #expect(loop.approvedWebFields.isEmpty)
        #expect(Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: onNoPage) != .run)
    }

    @Test func anAllowedNativeFieldNeedsNoWebApproval() {
        var loop = TaskLoop(allowedApps: ["com.apple.Safari"])
        #expect(Self.verdict(&loop, entering: .typeAt(text: "a", at: Self.point), at: Self.field("Title", inWebArea: false)) == .run)
    }

    static let page = "https://shop.example.com/cart"

    static func onPage(_ label: String, page: String? = page) -> StepTarget {
        StepTarget(
            appPID: 501, appName: "Safari", kind: .button, label: label, isSecure: false, takesText: false,
            frame: CGRect(x: 10, y: 40, width: 80, height: 24), place: .web(page: page)
        )
    }

    @discardableResult
    static func verdict(_ loop: inout TaskLoop, clicking target: StepTarget, marked: Bool = false) -> StepRisk.Verdict {
        verdict(&loop, entering: .click(at: point), at: target, marked: marked)
    }

    @Test func aNewTaskHasNoApprovedPages() {
        #expect(TaskLoop().approvedPages.isEmpty)
    }

    @Test func approvingAPageAskApprovesThatPageForLaterSteps() {
        var loop = TaskLoop()
        let asked = Self.verdict(&loop, clicking: Self.onPage("Details"))
        #expect(asked != .run)
        #expect(loop.approve(reread: Self.onPage("Details"), reuse: true) != nil)
        #expect(loop.approvedPages == [Self.page])
        #expect(Self.verdict(&loop, clicking: Self.onPage("4")) == .run)
    }

    @Test func approvingAnotherAskOnThePageDoesNotApproveThePage() {
        var loop = TaskLoop()
        let asked = Self.verdict(&loop, clicking: Self.onPage("Send"))
        #expect(asked == .ask(reason: "The button \"Send\" can send or submit something."))
        #expect(loop.approve(reread: Self.onPage("Send"), reuse: true) != nil)
        #expect(loop.approvedPages.isEmpty)
        #expect(Self.verdict(&loop, clicking: Self.onPage("4")) != .run)
    }

    @Test func approvingAModelMarkDoesNotApproveThePage() {
        var loop = TaskLoop()
        Self.verdict(&loop, clicking: Self.onPage("Details"), marked: true)
        #expect(loop.approve(reread: Self.onPage("Details"), reuse: true) != nil)
        #expect(loop.approvedPages.isEmpty)
    }

    @Test func approvingAnAskOnAPageWithNoAddressApprovesNothing() {
        var loop = TaskLoop()
        Self.verdict(&loop, clicking: Self.onPage("Details", page: nil))
        #expect(loop.approve(reread: Self.onPage("Details", page: nil), reuse: true) != nil)
        #expect(loop.approvedPages.isEmpty)
        #expect(Self.verdict(&loop, clicking: Self.onPage("Details", page: nil)) != .run)
    }

    @Test func aStepThatRanOnAPageDoesNotApproveIt() {
        var loop = TaskLoop()
        loop.stepTaken(.click(at: Self.point), target: Self.onPage("Details"))
        loop.stepTaken(.scroll(at: Self.point, lines: 3), target: Self.onPage("Details"))
        #expect(loop.approvedPages.isEmpty)
    }
}
