import AppKit
import WieldCore

extension MCPToolExecutor {
    func apply(_ plan: Plan, to target: ActTarget, view: MCPWindow, verdict: ActivityVerdict) async -> Bool {
        let deadline = min(budget.deadline(agent), grant?.deadline ?? .infinity)
        guard await reader.mcpMatches(target, step: plan.step, view: view), !Task.isCancelled,
              authorized(), Self.now < deadline else { return false }
        if let mutation = plan.mutation {
            let live = authorized
            guard await reader.mutate(mutation, step: plan.step, target: target, view: view, authorized: {
                Self.now < deadline && live()
            })
            else { return false }
            if !mutation.submits { return true }
            history?.typedBeforeSubmit(verdict, control: plan.control)
            let key = ActionStep.key(.return, modifiers: [])
            guard await reader.mcpMatches(target, step: key, view: view), authorized(),
                  !budget.expired(agent, now: Self.now), !Task.isCancelled else { return false }
            do {
                try audit.append(agent: agent.id, bundle: view.bundle, kind: .press, control: plan.control, verdict: .asked)
                var pressed = false
                defer {
                    let outcome: ActivityOutcome = paused || Task.isCancelled ? .paused : pressed ? .completed : .failed
                    history?.finish(.press, .asked, outcome, control: plan.control)
                }
                pressed = try await InputPoster.press(.return, modifiers: [], into: view.capture.pid) == nil
                return pressed
            } catch { return false }
        }
        do {
            switch plan.step {
            case let .click(point):
                guard try await InputPoster.move(to: point) == nil,
                      await reader.mcpMatches(target, step: plan.step, view: view),
                      front?.processIdentifier == view.capture.pid, authorized(), Self.now < deadline,
                      !Task.isCancelled else { return false }
                return try await InputPoster.click(at: point) == nil
            case let .key(key, modifiers):
                return try await InputPoster.press(key, modifiers: modifiers, into: view.capture.pid) == nil
            case let .scroll(point, lines):
                return try await InputPoster.scroll(at: point, lines: lines) == nil
            default: return false
            }
        } catch { return false }
    }
}
