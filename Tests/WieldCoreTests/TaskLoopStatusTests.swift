import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

struct StatusRow: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let status: String
    let watchesInput: Bool
    let holdsEsc: Bool
    let act: @Sendable () -> TaskLoop

    init(_ testDescription: String, status: String, watchesInput: Bool, holdsEsc: Bool, act: @escaping @Sendable () -> TaskLoop) {
        self.testDescription = testDescription
        self.status = status
        self.watchesInput = watchesInput
        self.holdsEsc = holdsEsc
        self.act = act
    }
}

struct ContinueRow: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let canContinue: Bool
    let act: @Sendable () -> (loop: TaskLoop, streaming: Bool, runs: [ActionRun])

    init(_ testDescription: String, canContinue: Bool, act: @escaping @Sendable () -> (loop: TaskLoop, streaming: Bool, runs: [ActionRun])) {
        self.testDescription = testDescription
        self.canContinue = canContinue
        self.act = act
    }
}

extension TaskLoopTests {
    static func runningRun() -> ActionRun {
        ActionRun(plan: replyWithSteps, replacing: nil)
    }

    /// A run that a pause cut while its step was in flight, before or after that step returned.
    static func pausedRun(returned: Bool) -> ActionRun {
        var run = runningRun()
        run.stop(.paused(.pointer))
        if returned { run.chunkEnded(halt: nil) }
        return run
    }

    static let continueRows: [ContinueRow] = [
        ContinueRow("a loop paused during a batch whose step is still in flight cannot continue", canContinue: false) {
            (pausedByPointer(), false, [pausedRun(returned: false)])
        },
        ContinueRow("a loop paused during a batch whose step returned can continue", canContinue: true) {
            (pausedByPointer(), false, [pausedRun(returned: true)])
        },
        ContinueRow("a loop paused while its reply still streams cannot continue", canContinue: false) {
            var loop = thinking(); loop.pause(.pointer); return (loop, true, [pausedRun(returned: true)])
        },
        ContinueRow("a loop paused after its reply stopped streaming can continue", canContinue: true) {
            var loop = thinking(); loop.pause(.pointer); return (loop, false, [pausedRun(returned: true)])
        },
        ContinueRow("an older run that ended does not hold back a run still stopping", canContinue: false) {
            (pausedByPointer(), false, [pausedRun(returned: true), pausedRun(returned: false)])
        },
        ContinueRow("a loop built paused, with its run stopped before any step, can continue", canContinue: true) {
            var run = runningRun(); run.chunkEnded(halt: .pause(.keyboard))
            return (TaskLoop(heldInput: .keyboard), false, [run])
        },
        ContinueRow("an acting loop cannot continue", canContinue: false) { (acting(), false, [runningRun()]) },
        ContinueRow("a stopped loop cannot continue", canContinue: false) { (stopped(), false, [pausedRun(returned: true)]) },
    ]

    @Test(arguments: continueRows)
    func continueWaitsUntilThePausedTurnsWorkReturns(_ row: ContinueRow) {
        let (loop, streaming, runs) = row.act()
        #expect(loop.canContinue(streaming: streaming, runs: runs) == row.canContinue)
    }

    static let liveAndEndedStatusRows: [StatusRow] = [
        StatusRow("acting with 0 steps", status: "Working. Wield took 0 steps.", watchesInput: true, holdsEsc: true) { acting() },
        StatusRow("acting with 1 step", status: "Working. Wield took 1 step.", watchesInput: true, holdsEsc: true) { acting(taking: 1) },
        StatusRow("acting with 2 steps", status: "Working. Wield took 2 steps.", watchesInput: true, holdsEsc: true) { acting(taking: 2) },
        StatusRow("asking", status: "Waiting for you. Wield took 2 steps.", watchesInput: false, holdsEsc: true) { asking(taking: 2) },
        StatusRow("looking", status: "Looking at the screen. Wield took 1 step.", watchesInput: true, holdsEsc: true) { looking(taking: 1) },
        StatusRow("thinking", status: "Thinking. Wield took 3 steps.", watchesInput: true, holdsEsc: true) { thinking(taking: 3) },
        StatusRow("ended done", status: "Done. Wield took 1 step.", watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 1); loop.batchEnded(finishesTask: true, failure: nil, lookBlocker: nil); return loop
        },
        StatusRow("ended at the step limit", status: "Wield stopped at its limit of 20 steps.", watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 20); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: nil); return loop
        },
        StatusRow("ended stopped", status: "Stopped. Wield took 0 steps.", watchesInput: false, holdsEsc: false) { stopped() },
        StatusRow("ended failed", status: "Failed after 2 steps: Wield could not take a screenshot.", watchesInput: false, holdsEsc: false) {
            var loop = looking(taking: 2); loop.fail(lookFailed); return loop
        },
        StatusRow("ended unable to look with Screen Recording off",
                  status: "Wield took 1 step. Turn on Screen Recording so Wield can look at the screen and go on.",
                  watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 1); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: .screenRecording); return loop
        },
        StatusRow("ended unable to look on a connection that sends no pictures",
                  status: "Wield took 3 steps. This connection does not send screenshots, so Wield cannot look at the screen and go on. Turn on \"Model accepts images\" for it in Settings if its model reads images.",
                  watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 3); loop.batchEnded(finishesTask: false, failure: nil, lookBlocker: .connection); return loop
        },
    ]

    static let pausedStatusRows: [StatusRow] = [
        StatusRow("paused by the pointer", status: "Paused because you moved the pointer.", watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 1); loop.pause(.pointer); return loop
        },
        StatusRow("paused by a key", status: "Paused because you pressed a key.", watchesInput: false, holdsEsc: false) {
            var loop = thinking(taking: 1); loop.pause(.keyboard); return loop
        },
        StatusRow("paused by a Wield window over the point",
                  status: "A Wield window covers the spot Wield needs. Move it, then click Continue.",
                  watchesInput: false, holdsEsc: false) {
            var loop = acting(); loop.pause(.wieldWindow); return loop
        },
        StatusRow("paused because Wield's panel has the keys",
                  status: "Paused because Wield's panel has keyboard focus and the next step types.",
                  watchesInput: false, holdsEsc: false) {
            var loop = acting(taking: 1); loop.pause(.wieldHasKeys); return loop
        },
    ]

    @Test(arguments: liveAndEndedStatusRows + pausedStatusRows)
    func eachPhaseShowsItsStatusLineAndInputFlags(_ row: StatusRow) {
        let loop = row.act()
        #expect(loop.status == row.status)
        #expect(loop.watchesInput == row.watchesInput)
        #expect(loop.holdsEsc == row.holdsEsc)
    }

    static let keysHiddenNotice =
        " Another app turned on secure keyboard entry, so Wield cannot see your key presses. Move the pointer to pause, or press Esc to stop."

    /// Each status row's loop, while another app holds secure keyboard entry.
    static let keysHiddenStatusRows: [StatusRow] = (liveAndEndedStatusRows + pausedStatusRows).map { row in
        StatusRow(
            "\(row.testDescription), keys hidden", status: row.status + (row.watchesInput ? keysHiddenNotice : ""),
            watchesInput: row.watchesInput, holdsEsc: row.holdsEsc
        ) {
            var loop = row.act(); loop.keysHidden = true; return loop
        }
    }

    /// Only a loop that watches input says so: a key press pauses no other phase.
    @Test(arguments: keysHiddenStatusRows)
    func whileKeysAreHiddenALoopThatWatchesInputSaysSo(_ row: StatusRow) {
        let loop = row.act()
        #expect(loop.status == row.status)
        #expect(loop.watchesInput == row.watchesInput)
        #expect(loop.holdsEsc == row.holdsEsc)
    }

    @Test func aNewTaskAssumesWieldSeesKeyPresses() {
        #expect(!TaskLoop().keysHidden)
    }
}
