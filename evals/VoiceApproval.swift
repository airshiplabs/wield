import Foundation

// For every pair of interruptions, return to the preview in the same session.
// Neither a previously used approval nor an interrupted one can authorize a later step.
@main
enum VoiceApproval {
    typealias Event = VoiceSessionState.Event
    typealias Interruption = (event: Event, phase: VoiceSessionState.Phase)
    typealias Approval = VoiceSessionState.ApprovalID

    static func main() {
        let interruptions: [Interruption] = [
            (.stop, .idle), (.physicalInput, .idle), (.screenLocked, .idle), (.sleep, .idle),
            (.sensitiveApp, .idle), (.targetChanged, .idle), (.utterance("Stop!"), .idle),
            (.utterance("cancel"), .idle), (.pause, .paused), (.utterance("pause"), .paused),
            (.fail, .error),
        ]
        for first in interruptions {
            for second in interruptions {
                verify([first, second])
            }
        }
        print("Verified \(interruptions.count * interruptions.count) voice approval sequences")
    }

    static func verify(_ interruptions: [Interruption]) {
        func fail(_ reason: String, line: Int = #line) -> Never {
            print("FAIL VoiceApproval.swift:\(line) \(interruptions) — \(reason)")
            exit(1)
        }

        var state = VoiceSessionState(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, mode: .act)
        var expired: [Approval] = []
        for round in 0...interruptions.count {
            state.handle(.start)
            guard state.phase == .listening else { fail("Start did not enter listening") }
            state.handle(.utterance("left half"))
            state.handle(.routed)
            state.handle(.requestApproval)
            guard let current = state.pendingApproval else { fail("Missing preview in round \(round)") }

            guard !expired.contains(current) else { fail("Preview reused an expired approval") }
            for event in expired.map(Event.hardwareApproved) + [.utterance("approve"), .utterance("left half")] {
                state.handle(event)
                guard state.pendingApproval == current else { fail("\(event) changed the preview") }
            }
            state.handle(.hardwareApproved(current))
            guard state.phase == .acting && state.pendingApproval == nil else { fail("Approval did not act once") }
            expired.append(current)

            if round == interruptions.count { return }
            state.handle(.requestApproval)
            guard let pending = state.pendingApproval, !expired.contains(pending) else {
                fail("The next step needs a fresh approval")
            }
            expired.append(pending)
            let (event, phase) = interruptions[round]
            state.handle(event)
            guard state.phase == phase && state.pendingApproval == nil else {
                fail("Expected \(phase) without approval after \(event), got \(state.phase)")
            }
            state.handle(.hardwareApproved(pending))
            guard state.phase == phase else { fail("Late approval changed \(phase) to \(state.phase)") }

            let expected = phase == .paused ? .listening : phase
            var spoken = state
            spoken.handle(.utterance("resume"))
            state.handle(.resume)
            guard state.phase == expected && spoken.phase == expected else {
                fail("Expected \(expected) on resume, got \(state.phase) directly and \(spoken.phase) by voice")
            }
        }
    }
}
