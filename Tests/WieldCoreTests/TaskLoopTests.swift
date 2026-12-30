import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

struct PhaseRow: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let phase: TaskLoop.Phase
    let stepsTaken: Int
    let act: @Sendable () -> TaskLoop

    init(_ testDescription: String, gives phase: TaskLoop.Phase, stepsTaken: Int = 0, act: @escaping @Sendable () -> TaskLoop) {
        self.testDescription = testDescription
        self.phase = phase
        self.stepsTaken = stepsTaken
        self.act = act
    }
}

@Suite struct TaskLoopTests {
    static let click = ActionStep.click(at: CGPoint(x: 10, y: 10))
    static let replyWithSteps = ActionPlan(steps: [click], markedByModel: [], finishesTask: false)
    static let replyWithNoSteps = ActionPlan(steps: [], markedByModel: [], finishesTask: true)
    static let lookFailed = "Wield could not take a screenshot."
    static let stepFailed = "The element is gone. Point at it again."

    // Each start below reaches its phase through the calls the view model makes.

    static func acting(taking count: Int = 0) -> TaskLoop {
        var loop = TaskLoop()
        for _ in 0..<count { loop.stepTaken(click, target: nil) }
        return loop
    }

    static func asking(taking count: Int = 0) -> TaskLoop {
        var loop = acting(taking: count)
        loop.asked()
        return loop
    }

    static func looking(taking count: Int = 0) -> TaskLoop {
        var loop = acting(taking: count)
        loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil)
        return loop
    }

    static func thinking(taking count: Int = 0) -> TaskLoop {
        var loop = looking(taking: count)
        loop.looked()
        return loop
    }

    static func pausedByPointer() -> TaskLoop {
        var loop = acting()
        loop.pause(.pointer)
        return loop
    }

    static func stopped() -> TaskLoop {
        var loop = acting()
        loop.stop()
        return loop
    }

    static let tableRows: [PhaseRow] = [
        PhaseRow("Ask from acting asks", gives: .asking) { var loop = acting(); loop.asked(); return loop },
        PhaseRow("Look taken from acting changes nothing", gives: .acting) { var loop = acting(); loop.looked(); return loop },
        PhaseRow("a reply with steps from acting changes nothing", gives: .acting) { var loop = acting(); loop.planArrived(replyWithSteps); return loop },
        PhaseRow("a reply with no steps from acting changes nothing", gives: .acting) { var loop = acting(); loop.planArrived(replyWithNoSteps); return loop },
        PhaseRow("Stop or the Esc run hotkey from acting ends stopped", gives: .ended(.stopped)) { var loop = acting(); loop.stop(); return loop },
        PhaseRow("a failure from acting ends failed", gives: .ended(.failed(lookFailed))) { var loop = acting(); loop.fail(lookFailed); return loop },

        PhaseRow("Ask from asking changes nothing", gives: .asking) { var loop = asking(); loop.asked(); return loop },
        PhaseRow("Batch ended from asking changes nothing", gives: .asking) {
            var loop = asking(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("Look taken from asking changes nothing", gives: .asking) { var loop = asking(); loop.looked(); return loop },
        PhaseRow("a reply with steps from asking changes nothing", gives: .asking) { var loop = asking(); loop.planArrived(replyWithSteps); return loop },
        PhaseRow("a reply with no steps from asking changes nothing", gives: .asking) { var loop = asking(); loop.planArrived(replyWithNoSteps); return loop },
        PhaseRow("Stop or the Esc run hotkey from asking ends stopped", gives: .ended(.stopped)) { var loop = asking(); loop.stop(); return loop },
        PhaseRow("a failure from asking changes nothing", gives: .asking) { var loop = asking(); loop.fail(lookFailed); return loop },

        PhaseRow("Ask from looking changes nothing", gives: .looking) { var loop = looking(); loop.asked(); return loop },
        PhaseRow("Batch ended from looking changes nothing", gives: .looking) {
            var loop = looking(); loop.batchEnded(finishesTask: true, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("Look taken from looking thinks", gives: .thinking) { var loop = looking(); loop.looked(); return loop },
        PhaseRow("a reply with steps from looking changes nothing", gives: .looking) { var loop = looking(); loop.planArrived(replyWithSteps); return loop },
        PhaseRow("a reply with no steps from looking changes nothing", gives: .looking) { var loop = looking(); loop.planArrived(replyWithNoSteps); return loop },
        PhaseRow("Stop or the Esc run hotkey from looking ends stopped", gives: .ended(.stopped)) { var loop = looking(); loop.stop(); return loop },
        PhaseRow("a failure from looking ends failed", gives: .ended(.failed(lookFailed))) { var loop = looking(); loop.fail(lookFailed); return loop },

        PhaseRow("Ask from thinking changes nothing", gives: .thinking) { var loop = thinking(); loop.asked(); return loop },
        PhaseRow("Batch ended from thinking changes nothing", gives: .thinking) {
            var loop = thinking(); loop.batchEnded(finishesTask: true, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("Look taken from thinking changes nothing", gives: .thinking) { var loop = thinking(); loop.looked(); return loop },
        PhaseRow("a reply with steps from thinking acts", gives: .acting) { var loop = thinking(); loop.planArrived(replyWithSteps); return loop },
        PhaseRow("a reply with no steps from thinking ends done", gives: .ended(.done)) { var loop = thinking(); loop.planArrived(replyWithNoSteps); return loop },
        PhaseRow("Stop or the Esc run hotkey from thinking ends stopped", gives: .ended(.stopped)) { var loop = thinking(); loop.stop(); return loop },
        PhaseRow("a failure from thinking ends failed", gives: .ended(.failed(lookFailed))) { var loop = thinking(); loop.fail(lookFailed); return loop },

        PhaseRow("Ask after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.asked(); return loop },
        PhaseRow("Batch ended after the loop ended changes nothing", gives: .ended(.stopped)) {
            var loop = stopped(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("Look taken after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.looked(); return loop },
        PhaseRow("a reply with steps after the loop ended changes nothing", gives: .ended(.stopped)) {
            var loop = stopped(); loop.planArrived(replyWithSteps); return loop
        },
        PhaseRow("a reply with no steps after the loop ended changes nothing", gives: .ended(.stopped)) {
            var loop = stopped(); loop.planArrived(replyWithNoSteps); return loop
        },
        PhaseRow("Stop after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.stop(); return loop },
        PhaseRow("a failure after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.fail(lookFailed); return loop },
    ]

    static let batchEndRows: [PhaseRow] = [
        PhaseRow("a batch with a failed step ends failed, also when the plan finishes the task", gives: .ended(.failed(stepFailed))) {
            var loop = acting(); loop.batchEnded(finishesTask: true, failure: stepFailed, lookBlocker: nil); return loop
        },
        PhaseRow("a batch that finishes the task ends done", gives: .ended(.done)) {
            var loop = acting(); loop.batchEnded(finishesTask: true, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("a batch with no steps left ends at the limit, also when Wield cannot look", gives: .ended(.stepLimit), stepsTaken: 20) {
            var loop = acting(taking: 20); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: .screenRecording); return loop
        },
        PhaseRow("a batch with Screen Recording off ends unable to look", gives: .ended(.cannotLook(.screenRecording))) {
            var loop = acting(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: .screenRecording); return loop
        },
        PhaseRow("a batch on a connection that sends no pictures ends unable to look", gives: .ended(.cannotLook(.connection))) {
            var loop = acting(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: .connection); return loop
        },
        PhaseRow("any other batch end looks", gives: .looking) {
            var loop = acting(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("a batch that finishes the task at 20 steps ends done, not at the limit", gives: .ended(.done), stepsTaken: 20) {
            var loop = acting(taking: 20); loop.batchEnded(finishesTask: true, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("a step taken while acting counts and keeps acting", gives: .acting, stepsTaken: 1) {
            var loop = acting(); loop.stepTaken(click, target: nil); return loop
        },
        PhaseRow("a step taken while asking counts and keeps asking", gives: .asking, stepsTaken: 1) {
            var loop = asking(); loop.stepTaken(click, target: nil); return loop
        },
        PhaseRow("a step taken while looking counts and keeps looking", gives: .looking, stepsTaken: 1) {
            var loop = looking(); loop.stepTaken(click, target: nil); return loop
        },
        PhaseRow("a step taken while thinking counts and keeps thinking", gives: .thinking, stepsTaken: 1) {
            var loop = thinking(); loop.stepTaken(click, target: nil); return loop
        },
        PhaseRow("a step taken after the loop ended counts and keeps it ended", gives: .ended(.stopped), stepsTaken: 1) {
            var loop = stopped(); loop.stepTaken(click, target: nil); return loop
        },
    ]

    static let approveRows: [PhaseRow] = [
        PhaseRow("Approve from asking acts", gives: .acting) { var loop = asking(); loop.approved(); return loop },
        PhaseRow("Approve from acting changes nothing", gives: .acting) { var loop = acting(); loop.approved(); return loop },
        PhaseRow("Approve from looking changes nothing", gives: .looking) { var loop = looking(); loop.approved(); return loop },
        PhaseRow("Approve from thinking changes nothing", gives: .thinking) { var loop = thinking(); loop.approved(); return loop },
        PhaseRow("Approve while paused changes nothing", gives: .paused(.pointer)) { var loop = pausedByPointer(); loop.approved(); return loop },
        PhaseRow("Approve after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.approved(); return loop },
    ]

    static let pauseRows: [PhaseRow] = [
        PhaseRow("a pause from acting pauses", gives: .paused(.pointer)) { var loop = acting(); loop.pause(.pointer); return loop },
        PhaseRow("a pause from asking changes nothing", gives: .asking) { var loop = asking(); loop.pause(.pointer); return loop },
        PhaseRow("a pause from looking pauses", gives: .paused(.keyboard)) { var loop = looking(); loop.pause(.keyboard); return loop },
        PhaseRow("a pause from thinking pauses", gives: .paused(.pointer)) { var loop = thinking(); loop.pause(.pointer); return loop },
        PhaseRow("a second pause keeps the first reason", gives: .paused(.pointer)) { var loop = pausedByPointer(); loop.pause(.keyboard); return loop },
        PhaseRow("a pause after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.pause(.pointer); return loop },
        PhaseRow("Stop while paused ends stopped", gives: .ended(.stopped)) { var loop = pausedByPointer(); loop.stop(); return loop },
        PhaseRow("a step taken while paused counts and keeps it paused", gives: .paused(.pointer), stepsTaken: 1) {
            var loop = pausedByPointer(); loop.stepTaken(click, target: nil); return loop
        },
        PhaseRow("Ask while paused changes nothing", gives: .paused(.pointer)) { var loop = pausedByPointer(); loop.asked(); return loop },
        PhaseRow("Batch ended while paused changes nothing", gives: .paused(.pointer)) {
            var loop = pausedByPointer(); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil); return loop
        },
        PhaseRow("a batch with a failed step that ends while paused ends failed", gives: .ended(.failed(stepFailed))) {
            var loop = pausedByPointer(); loop.batchEnded(finishesTask: false, failure: stepFailed, lookBlocker: nil); return loop
        },
        PhaseRow("Look taken while paused changes nothing", gives: .paused(.pointer)) { var loop = pausedByPointer(); loop.looked(); return loop },
        PhaseRow("a reply with steps while paused changes nothing", gives: .paused(.pointer)) {
            var loop = pausedByPointer(); loop.planArrived(replyWithSteps); return loop
        },
        PhaseRow("a reply with no steps while paused changes nothing", gives: .paused(.pointer)) {
            var loop = pausedByPointer(); loop.planArrived(replyWithNoSteps); return loop
        },
        PhaseRow("a failure while paused changes nothing", gives: .paused(.pointer)) { var loop = pausedByPointer(); loop.fail(lookFailed); return loop },
        PhaseRow("Continue from acting changes nothing", gives: .acting) { var loop = acting(); loop.resume(lookBlocker: nil); return loop },
        PhaseRow("Continue from asking changes nothing", gives: .asking) { var loop = asking(); loop.resume(lookBlocker: nil); return loop },
        PhaseRow("a second Continue, from looking, changes nothing", gives: .looking) { var loop = looking(); loop.resume(lookBlocker: nil); return loop },
        PhaseRow("Continue from thinking changes nothing", gives: .thinking) { var loop = thinking(); loop.resume(lookBlocker: nil); return loop },
        PhaseRow("Continue after the loop ended changes nothing", gives: .ended(.stopped)) { var loop = stopped(); loop.resume(lookBlocker: nil); return loop },
        PhaseRow("a loop built with held input starts paused with no step taken", gives: .paused(.pointer)) { TaskLoop(heldInput: .pointer) },
        PhaseRow("Continue on a loop built paused looks", gives: .looking) {
            var loop = TaskLoop(heldInput: .pointer); loop.resume(lookBlocker: nil); return loop
        },
        PhaseRow("Continue on a loop built paused with Screen Recording off ends unable to look", gives: .ended(.cannotLook(.screenRecording))) {
            var loop = TaskLoop(heldInput: .keyboard); loop.resume(lookBlocker: .screenRecording); return loop
        },
        PhaseRow("Continue on a loop built paused on a connection that sends no pictures ends unable to look", gives: .ended(.cannotLook(.connection))) {
            var loop = TaskLoop(heldInput: .pointer); loop.resume(lookBlocker: .connection); return loop
        },
        PhaseRow("Continue after a pause during a batch looks", gives: .looking, stepsTaken: 2) {
            var loop = acting(taking: 2); loop.pause(.keyboard); loop.resume(lookBlocker: nil); return loop
        },
        PhaseRow("Continue after a pause during a batch with Screen Recording off ends unable to look",
                 gives: .ended(.cannotLook(.screenRecording)), stepsTaken: 2) {
            var loop = acting(taking: 2); loop.pause(.pointer); loop.resume(lookBlocker: .screenRecording); return loop
        },
        PhaseRow("Continue after a pause during a batch on a connection that sends no pictures ends unable to look",
                 gives: .ended(.cannotLook(.connection)), stepsTaken: 2) {
            var loop = acting(taking: 2); loop.pause(.pointer); loop.resume(lookBlocker: .connection); return loop
        },
        PhaseRow("Continue after a pause during the 20th step ends at the limit", gives: .ended(.stepLimit), stepsTaken: 20) {
            var loop = acting(taking: 19)
            loop.pause(.pointer)
            loop.stepTaken(click, target: nil)
            loop.resume(lookBlocker: nil)
            return loop
        },
    ]

    @Test(arguments: tableRows + batchEndRows + approveRows + pauseRows)
    func eachEventMovesEachPhaseToThePhaseInTheTable(_ row: PhaseRow) {
        let loop = row.act()
        #expect(loop.phase == row.phase)
        #expect(loop.stepsTaken == row.stepsTaken)
    }
}
