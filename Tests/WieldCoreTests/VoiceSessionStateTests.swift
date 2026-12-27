import Foundation
import Testing
@testable import WieldCore

@Suite struct VoiceSessionStateTests {
    typealias Event = VoiceSessionState.Event

    private func session(_ events: [Event], mode: VoiceControlMode = .act) -> VoiceSessionState {
        var state = VoiceSessionState(id: UUID(), mode: mode)
        for event in events { state.handle(event) }
        return state
    }

    private let plan: [Event] = [.start, .utterance("open Notes"), .routed]
    private var waiting: VoiceSessionState { session(plan + [.requestApproval]) }

    @Test func guideIsDefaultAndNeverActs() throws {
        var guide = VoiceSessionState(id: UUID())
        #expect(guide.mode == .guide)
        #expect(guide.phase == .idle)
        guide.handle(.start)
        #expect(guide.phase == .listening)
        guide.handle(.utterance(" \n "))
        #expect(guide.phase == .listening)
        guide.handle(.utterance("show me"))
        #expect(guide.phase == .routing)
        guide.handle(.routed)
        #expect(guide.phase == .guiding)
        let id = try #require(waiting.pendingApproval)
        guide.handle(.requestApproval)
        guide.handle(.hardwareApproved(id))
        #expect(guide.phase == .guiding)
        guide.handle(.speak)
        #expect(guide.phase == .speaking)
        guide.handle(.finish)
        #expect(guide.phase == .idle)
    }

    @Test func onlyMatchingHardwareApprovalAllowsOneStep() throws {
        var state = session(plan)
        #expect(state.phase == .planning)
        state.handle(.requestApproval)
        let id = try #require(state.pendingApproval)
        let foreign = try #require(waiting.pendingApproval)
        for event: Event in [.hardwareApproved(foreign), .routed, .start, .finish, .speak, .requestApproval, .resume] {
            state.handle(event)
            #expect(state.phase == .awaitingHardwareApproval && state.pendingApproval == id)
        }
        state.handle(.hardwareApproved(id))
        #expect(state.phase == .acting && state.pendingApproval == nil)
        state.handle(.requestApproval)
        let next = try #require(state.pendingApproval)
        #expect(next != id)
        state.handle(.hardwareApproved(id))
        #expect(state.phase == .awaitingHardwareApproval)
        state.handle(.hardwareApproved(next))
        #expect(state.phase == .acting)
        state.handle(.speak)
        #expect(state.phase == .speaking)
    }

    @Test(arguments: ["yes", "approve", "confirm", "do it", "YES!", "undo", "resume", "open Notes", "click approve"])
    func speechCannotConfirm(_ phrase: String) {
        var state = waiting
        let before = state
        state.handle(.utterance(phrase))
        #expect(state == before)
    }

    @Test func interruptionClearsEveryPhaseAndLateApprovals() throws {
        var acting = waiting
        let id = try #require(acting.pendingApproval)
        acting.handle(.hardwareApproved(id))
        let states = [
            session([]), session([.start]), session([.start, .utterance("hello")]),
            session(plan, mode: .guide), session(plan), waiting, acting, session(plan + [.speak]),
            session(plan + [.pause]), session(plan + [.fail]),
        ]
        #expect(Set(states.map(\.phase)) == Set(VoiceSessionState.Phase.allCases))
        for event: Event in [.utterance("STOP!"), .utterance("cancel"), .utterance("Stop…"), .utterance("Stop,"),
                             .utterance("cancel …"), .physicalInput, .screenLocked,
                             .sleep, .sensitiveApp, .targetChanged, .stop] {
            for var state in states {
                let pending = state.pendingApproval
                state.handle(event)
                #expect(state.phase == .idle && state.pendingApproval == nil)
                state.handle(.hardwareApproved(pending ?? id))
                state.handle(.resume)
                state.handle(.routed)
                #expect(state.phase == .idle)
            }
        }
    }

    @Test func pauseResumeAndFailureDiscardConsent() throws {
        var state = waiting
        let id = try #require(state.pendingApproval)
        state.handle(.utterance("pause"))
        #expect(state.phase == .paused && state.pendingApproval == nil)
        state.handle(.utterance("resume"))
        #expect(state.phase == .listening)
        state.handle(.utterance("next"))
        state.handle(.routed)
        state.handle(.requestApproval)
        state.handle(.hardwareApproved(id))
        #expect(state.phase == .awaitingHardwareApproval && state.pendingApproval != id)
        state.handle(.fail)
        #expect(state.phase == .error && state.pendingApproval == nil)
        state.handle(.start)
        #expect(state.phase == .listening)
    }
}
