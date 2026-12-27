import Foundation

public enum VoiceControlMode: Sendable { case guide, act }

/// One controller owns this state and supplies a fresh ID on construction. Leaving a phase
/// cancels its outstanding work. The controller stops input, speech and dispatch on interruption.
public struct VoiceSessionState: Sendable, Equatable {
    public enum Phase: CaseIterable, Sendable {
        case idle, listening, routing, guiding, planning, awaitingHardwareApproval, acting, speaking, paused, error
    }

    public struct ApprovalID: Equatable, Sendable {
        fileprivate let session: UUID
        fileprivate let sequence: UInt64
    }

    public enum Event: Sendable {
        case start, utterance(String), routed, requestApproval
        /// Only the hardware click verifier may send this for the displayed step.
        case hardwareApproved(ApprovalID)
        case speak, finish, fail, pause, resume, stop
        case physicalInput, screenLocked, sleep, sensitiveApp, targetChanged
    }

    public let mode: VoiceControlMode
    public private(set) var phase: Phase = .idle
    private let id: UUID
    private var sequence: UInt64 = 0

    public init(id: UUID, mode: VoiceControlMode = .guide) {
        self.id = id
        self.mode = mode
    }

    public var pendingApproval: ApprovalID? {
        phase == .awaitingHardwareApproval ? ApprovalID(session: id, sequence: sequence) : nil
    }

    public mutating func handle(_ event: Event) {
        switch event {
        case .stop, .physicalInput, .screenLocked, .sleep, .sensitiveApp, .targetChanged:
            phase = .idle
        case .utterance(let text):
            switch RuleRouter.control(text) {
            case .stop, .cancel: phase = .idle
            case .pause: handle(.pause)
            case .resume: handle(.resume)
            case .undo, nil:
                if phase == .listening, !text.allSatisfy(\.isWhitespace) { phase = .routing }
            }
        case .start:
            if phase == .idle || phase == .error { phase = .listening }
        case .routed:
            if phase == .routing { phase = mode == .guide ? .guiding : .planning }
        case .requestApproval:
            if phase == .planning || phase == .acting {
                sequence += 1
                phase = .awaitingHardwareApproval
            }
        case .hardwareApproved(let approval):
            if pendingApproval == approval { phase = .acting }
        case .speak:
            if phase == .guiding || phase == .planning || phase == .acting { phase = .speaking }
        case .finish:
            if phase == .guiding || phase == .planning || phase == .acting || phase == .speaking { phase = .idle }
        case .fail:
            if phase != .idle { phase = .error }
        case .pause:
            if phase != .idle && phase != .error { phase = .paused }
        case .resume:
            // Never restart a step from speech. Listen for a new request.
            if phase == .paused { phase = .listening }
        }
    }
}
