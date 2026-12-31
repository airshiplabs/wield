import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

struct MCPPolicyTests {
    @Test func defaultsAndRevocation() throws {
        let token = MCPPolicy.newToken()
        #expect(token.utf8.count == 32)
        var agent = MCPPolicy.Agent(id: "test", tokenHash: try #require(MCPPolicy.digest(token)))
        #expect(MCPPolicy.authenticate(token, in: [agent]) == agent)
        #expect(MCPPolicy.authenticate(token, in: []) == nil)
        #expect(MCPPolicy.authenticate(MCPPolicy.newToken(), in: [agent]) == nil)
        #expect(MCPPolicy.digest("short") == nil)
        #expect(agent.denial(bundle: "example", name: "Notes", writing: false) == "policy: app")
        agent.apps = ["example", "com.apple.MobileSMS"]
        #expect(agent.denial(bundle: "example", name: "Notes", writing: true) == "policy: read-only")
        #expect(agent.denial(bundle: "example", name: "Systemeinstellungen", writing: false) == "sensitive-app")
        #expect(agent.denial(bundle: "com.apple.MobileSMS", name: "Berichten", writing: true) == "sensitive-app")
    }

    @Test func omittedSessionHasOneBudget() {
        var task = MCPPolicy.TaskBudget(start: 5)
        let agent = MCPPolicy.Agent(id: "test", tokenHash: "")
        for _ in 1...25 { #expect(task.consume(agent, now: 6) == nil) }
        #expect(task.consume(agent, now: 7) == "policy: step limit")
        #expect(task.consume(agent, now: 605) == "policy: time limit")
    }

    @Test func ownershipAndGrant() {
        var owners = MCPPolicy.Owners()
        let first = owners.acquire("example")
        #expect(first == true)
        let busy = owners.acquire("example")
        #expect(busy == false)
        owners.release("example")
        let next = owners.acquire("example")
        #expect(next == true)
        let approved = MCPPolicy.Window(pid: 3, id: 1, bounds: CGRect(x: 0, y: 0, width: 100, height: 80))
        var grant = MCPPolicy.Grant(window: approved, start: 0)
        let otherPID = grant.use(window: MCPPolicy.Window(pid: 4, id: 1, bounds: approved.bounds), now: 1)
        #expect(otherPID == false)
        let expired = grant.use(window: approved, now: 300)
        #expect(expired == false)
        for _ in 1...10 {
            let permitted = grant.use(window: approved, now: 1)
            #expect(permitted == true)
        }
        let spent = grant.use(window: approved, now: 2)
        #expect(spent == false)
    }

    @Test func actionsRespectPrivacyAndApproval() {
        func target(_ label: String, secure: Bool = false) -> StepTarget {
            StepTarget(appPID: 1234567, appName: "Fixture", bundleIdentifier: "example",
                       kind: .button, label: label, isSecure: secure, takesText: false,
                       frame: CGRect(x: 5, y: 5, width: 60, height: 30), place: .native)
        }
        for step in [ActionStep.type(text: "Sample", control: 1), .replace(text: "Sample"), .press(control: 1)] {
            let verdict = MCPPolicy.judge(step, target: target("Field", secure: true), changed: false)
            guard case .refuse(_, "secure-field") = verdict else { Issue.record("Protected control allowed"); continue }
        }
        for label in ["Authorize", "Delete", "Confirm", "Send", "Pay"] {
            let verdict = MCPPolicy.judge(.press(control: 1), target: target(label), changed: false)
            guard case .ask = verdict else { Issue.record("Expected physical approval for \(label)"); continue }
        }
        let show = target("Show")
        #expect(MCPPolicy.judge(.press(control: 1), target: show, changed: false) == .run)
        for step in [ActionStep.press(control: 1), .key(.return, modifiers: []), .key(.delete, modifiers: [.command])] {
            let verdict = MCPPolicy.judge(step, target: show, changed: true)
            guard case .ask = verdict else { Issue.record("Expected a batch stop"); continue }
        }
    }
}
