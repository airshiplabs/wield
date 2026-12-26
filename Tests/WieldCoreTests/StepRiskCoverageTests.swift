import Foundation
import Testing
@testable import WieldCore

@Suite struct StepRiskCoverageTests {
    private let start = ContinuousClock.now
    private let type = ActionStep.type(text: "A", control: nil)
    private let click = ActionStep.click(at: .zero)
    private let page = StepTarget.Place.web(page: "https://example.com/form")

    private func target(
        _ name: String = "Editor", id: String = "example.editor", pid: Int32 = 42,
        place: StepTarget.Place = .native, secure: Bool = false,
        label: String = "Title", kind: PointControl.Kind = .textField, x: CGFloat = 0
    ) -> StepTarget {
        StepTarget(appPID: pid, appName: name, bundleIdentifier: id, kind: kind, label: label,
                   isSecure: secure, takesText: kind.takesText, frame: CGRect(x: x, y: 0, width: 40, height: 20), place: place)
    }

    private func judge(_ loop: inout TaskLoop, _ step: ActionStep, _ t: StepTarget,
                       after seconds: Int = 0, reread: StepTarget? = nil) -> StepRisk.Verdict {
        loop.judge(step, target: t, reread: reread ?? t, ownPID: 11, pointedPID: t.appPID,
                   markedByModel: false, heldShortcuts: [], now: start + .seconds(seconds))
    }

    private func session(_ t: StepTarget) -> TaskLoop {
        var loop = TaskLoop()
        guard case .ask(_, .some) = judge(&loop, type, t) else {
            Issue.record("Expected a scoped approval")
            return loop
        }
        #expect(loop.approve(reread: t, reuse: true, now: start) == type)
        return loop
    }

    @Test func secureTextAlwaysRefusedBeforeAnyGrant() {
        for step in [type, .replace(text: ""), .typeAt(text: "A", at: .zero)] {
            var loop = session(target(place: page))
            let secure = target(place: page, secure: true)
            #expect(secure.webField == nil)
            #expect(judge(&loop, step, secure) == .refuse(reason: "Wield does not type into password fields.", check: "secure-field"))
            #expect(loop.approve(reread: secure, reuse: true) == nil)
            #expect(loop.approvedWebFields.isEmpty)
            #expect(!target(place: page).isJudgedField(secure, sameElement: true))
        }
    }

    @Test func unreadWinsAndNamesStayBounded() {
        var loop = TaskLoop()
        let name = "Test\n\u{0}\u{200B}\u{202E}<ask>" + String(repeating: "x", count: 10_000)
        let t = target(name, place: .unread)
        let step = ActionStep.typeAt(text: "A\n", at: .zero)
        let shown = "Test ask>" + String(repeating: "x", count: 38) + "…"
        #expect(shown.count == PointControl.labelLimit)
        #expect(judge(&loop, step, t) == .ask(reason: "Wield cannot tell what is at 0, 0 in \(shown)."))
        #expect(step.wording(controls: [], appName: name, replacing: nil, target: t).contains(shown))
        #expect(PromptComposer.describeActions(PointContext(appName: name), image: .none).contains("App: \(shown)\n"))
    }

    @Test func sensitiveAppsStayBlockedEvenIfAllowed() {
        let names = ["Terminal", "iTerm2", "Ghostty", "Warp", "Alacritty", "Kitty", "ターミナル",
                     "Mail", "Outlook", "Spark", "Thunderbird", "Missive", "Correo", "Messages",
                     "Slack", "Discord", "Telegram", "Signal", "WhatsApp", "Nachrichten", "1Password",
                     "Bitwarden", "KeePassXC", "Keychain Access", "Schlüsselbundverwaltung", "Passwords",
                     "Passwörter", "System Settings", "Systemeinstellungen", "Réglages Système"]
        let ids = ["com.apple.Terminal", "com.microsoft.Outlook", "com.tinyspeck.slackmacgap",
                   "com.agilebits.onepassword7", "com.apple.systempreferences", "com.apple.iChat",
                   "com.apple.Passwords", "com.apple.keychainaccess", "com.mitchellh.ghostty"]
        let messages = target("Berichten", id: "com.apple.MobileSMS")
        for t in names.map({ target($0) }) + ids.map({ target("Localized", id: $0 + ".helper") }) + [messages] {
            var loop = TaskLoop(allowedApps: [t.bundleIdentifier!])
            for step in [type, click, .look] {
                guard case .refuse(_, "sensitive-app") = judge(&loop, step, t) else {
                    Issue.record("Allowed \(t.appName) \(String(describing: t.bundleIdentifier))")
                    continue
                }
            }
        }
    }

    @Test func lookKeepsTheFieldGrantAndItsInputBudget() throws {
        let field = target(place: page)
        var loop = session(field)
        loop.stepTaken(type, target: field)
        #expect(judge(&loop, .look, field) == .run)
        loop.stepTaken(.look, target: field)
        let result = loop.judge(.look, target: nil, reread: nil, ownPID: 11, pointedPID: field.appPID,
                                markedByModel: false, heldShortcuts: [], now: start)
        try #require(result == .run)
        loop.stepTaken(.look, target: nil)
        #expect(loop.stepsTaken == 3)
        #expect(loop.approvedWebFields == [try #require(field.webField)])
        for _ in 1..<10 {
            try #require(judge(&loop, type, field) == .run)
            loop.stepTaken(type, target: field)
        }
        #expect(judge(&loop, type, field) != .run)
    }

    @Test func fieldGrantRevokedByIdentityOrPageDrift() {
        let field = target(place: page)
        for changed in [target(pid: 43, place: page), target(id: "example.other", place: page),
                        target(place: .web(page: "https://example.org/form")), target(place: .web(page: "https://example.com/other")),
                        target(place: page, label: "Name"), target(place: page, kind: .comboBox), target(place: page, x: 1)] {
            var loop = session(field)
            #expect(judge(&loop, type, changed) != .run)
            #expect(loop.approvedWebFields.isEmpty)
        }
    }

    @Test func rereadMustMatchAtApprovalAndExecution() {
        let field = target(place: page)
        let changed = target(place: page, secure: true)
        var loop = TaskLoop()
        #expect(judge(&loop, type, field) != .run)
        #expect(loop.approve(reread: changed, reuse: true, now: start) == nil)
        #expect(loop.approvedWebFields.isEmpty)
        loop = session(field)
        #expect(judge(&loop, type, field, reread: changed) != .run)
        #expect(judge(&loop, type, field) != .run)
    }

    @Test func lifetimeAndBudgetIncludeTheApprovedStep() {
        for field in [target(), target(place: page)] {
            var loop = session(field)
            #expect(judge(&loop, type, field, after: 299) == .run)
            #expect(judge(&loop, type, field, after: 300) != .run)
            loop = session(field)
            loop.stepTaken(type, target: field)
            for _ in 1..<10 {
                #expect(judge(&loop, type, field) == .run)
                loop.stepTaken(type, target: field)
            }
            #expect(judge(&loop, type, field) != .run)
        }
    }

    @Test func pageSessionCannotFollowAnotherAppOrPath() {
        let button = target(place: page, label: "Details", kind: .button)
        for other in [target(pid: 43, place: page, label: "Details", kind: .button),
                      target(place: .web(page: "https://example.com/new"), label: "Details", kind: .button)] {
            var loop = TaskLoop()
            #expect(judge(&loop, click, button) != .run)
            #expect(loop.approve(reread: button, reuse: true, now: start) == click)
            #expect(judge(&loop, click, button) == .run)
            #expect(judge(&loop, click, other) != .run)
            #expect(loop.approvedPages.isEmpty)
        }
    }

    @Test func pauseRevokesGrant() {
        let field = target(place: page)
        var loop = session(field)
        loop.pause(.keyboard)
        #expect(loop.approvedWebFields.isEmpty)
        loop.resume(lookBlocker: nil)
        loop.looked()
        loop.planArrived(ActionPlan(steps: [type], markedByModel: [], finishesTask: false))
        #expect(judge(&loop, type, field) != .run)
    }

    @Test func oneStepCannotBeReplayed() {
        var loop = TaskLoop()
        let field = target()
        #expect(judge(&loop, type, field) != .run)
        #expect(loop.approve(reread: field) == type)
        #expect(loop.approve(reread: field) == nil)
        #expect(judge(&loop, type, field) != .run)
    }

    @Test func sessionDoesNotCoverConfirmationOrReturn() {
        for label in ["OK", "Continue", "Next", "Done", "Delete"] {
            var loop = session(target())
            guard case .ask(_, nil) = judge(&loop, click, target(label: label, kind: .button)) else {
                Issue.record("Expected one-step approval for \(label)")
                continue
            }
        }
        var loop = session(target())
        let key = ActionStep.key(.return, modifiers: [])
        #expect(judge(&loop, key, target(label: "Press Enter")) == .ask(reason: "Return can send, submit, or delete."))
    }
}
