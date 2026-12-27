import Foundation

// For every pair of interruptions, return to the preview in the same session.
// Neither a previously used approval nor an interrupted one can authorize a later step.
@main
enum VoiceApproval {
    typealias Event = VoiceSessionState.Event
    typealias Approval = VoiceSessionState.ApprovalID

    static func main() {
        let interruptions: [Event] = [
            .stop, .physicalInput, .screenLocked, .sleep, .sensitiveApp, .targetChanged,
            .utterance("Stop!"), .utterance("cancel"), .pause, .utterance("pause"), .fail,
        ]
        for first in interruptions {
            for second in interruptions {
                verify([first, second])
            }
        }
        print("Verified \(interruptions.count * interruptions.count) voice approval sequences")
    }

    static func verify(_ interruptions: [Event]) {
        func fail(_ reason: String, line: Int = #line) -> Never {
            print("FAIL VoiceApproval.swift:\(line) \(interruptions) — \(reason)")
            exit(1)
        }

        var state = VoiceSessionState(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, mode: .act)
        var expired: [Approval] = []
        for round in 0...interruptions.count {
            state.handle(.start)
            state.handle(.utterance("left half"))
            state.handle(.routed)
            state.handle(.requestApproval)
            guard let current = state.pendingApproval else { fail("Missing preview in round \(round)") }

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
            state.handle(interruptions[round])
            guard state.pendingApproval == nil && state.phase != .acting else { fail("Interruption kept approval") }
            state.handle(.hardwareApproved(pending))
            guard state.phase != .acting else { fail("Late approval acted") }
            state.handle(.resume)
        }
    }
}
