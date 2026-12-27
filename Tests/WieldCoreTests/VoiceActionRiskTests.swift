import Foundation
import Testing
@testable import WieldCore

@Suite struct VoiceActionRiskTests {
    private func target(_ bundle: String = "com.example.Editor", pid: Int32 = 11, secure: Bool = false) -> StepTarget {
        .init(appPID: pid, appName: "Editor", bundleIdentifier: bundle, kind: nil, label: nil,
              isSecure: secure, takesText: false, frame: CGRect(x: 0, y: 0, width: 500, height: 400), place: .native)
    }

    private func judge(_ loop: inout TaskLoop, _ step: ActionStep, _ t: StepTarget) -> StepRisk.Verdict {
        loop.judge(step, target: t, reread: t, ownPID: 42, pointedPID: 11, markedByModel: false, heldShortcuts: [])
    }

    private let effects: [ActionStep] = [
        .openApp(bundleID: "com.example.Other", name: "Other"), .focusApp(bundleID: "com.example.Other", name: "Other"),
        .menu(path: ["File", "Delete"], appBundleID: "com.example.Editor"),
        .menu(path: ["View", "Zoom"], appBundleID: "com.example.Editor"),
        .windowLayout(.leftHalf), .key(.return, modifiers: []), .scroll(at: .zero, lines: 2)
    ]

    @Test func oneApprovalPerEffectEvenInAllowedApps() {
        for step in effects {
            var loop = TaskLoop(allowedApps: ["com.example.Editor"], origin: .voiceWholeScreen)
            guard case .ask(_, nil) = judge(&loop, step, target()) else { Issue.record("Missing one-shot ask"); continue }
            #expect(loop.approve(reread: target(), reuse: true) == step)
            #expect(loop.approve(reread: target()) == nil)
            #expect(judge(&loop, step, target()) != .run)
            #expect(loop.approve(reread: target(pid: 12)) == nil)
        }
    }

    @Test func refusalAndDrift() {
        for step in effects + [.openApp(bundleID: "com.apple.mail", name: "Inbox")] {
            for t in [target("com.apple.mail"), target(secure: true), target(pid: 42), target(pid: 12)] {
                var loop = TaskLoop(origin: .voiceWholeScreen)
                if case .refuse = judge(&loop, step, t) {} else { Issue.record("Unsafe target") }
            }
        }
        for step in [ActionStep.focusApp(bundleID: "com.apple.mail", name: "Inbox"),
                     .openApp(bundleID: "com.apple.mail", name: "Inbox"),
                     .menu(path: ["File", "Open"], appBundleID: "com.example.Other"),
                     .type(text: "hello", control: nil)] {
            var loop = TaskLoop(origin: .voiceWholeScreen)
            if case .refuse = judge(&loop, step, target()) {} else { Issue.record("Unsafe step") }
        }
    }

    private func parse(_ json: String) throws -> ActionPlan {
        try ActionReply.plan(in: "<wield_actions>[\(json)]</wield_actions>", scope: .nothingToActOn,
                             picture: nil, origin: .voiceWholeScreen)
    }

    @Test func voiceOnlySchema() throws {
        #expect(try parse(#"{"action":"windowLayout","layout":"rightHalf"}"#).steps == [.windowLayout(.rightHalf)])
        #expect(try parse(#"{"action":"openApp","name":"Other","bundleID":"com.example.Other"}"#).steps == [effects[0]])
        #expect(try parse(#"{"action":"focusApp","name":"Other","bundleID":"com.example.Other"}"#).steps == [effects[1]])
        #expect(try parse(#"{"action":"menu","path":["File","Delete"],"appBundleID":"com.example.Editor"}"#).steps == [effects[2]])
        for invalid in [#"{"action":"shell"}"#, #"{"action":"done","extra":1}"#,
                        #"{"action":"key","key":"return","command":"extra"}"#, #"{"action":"type","text":"x"}"#,
                        #"{"action":"openApp","bundleID":"com.apple.mail","name":"Mail"}"#,
                        #"{"action":"windowLayout","layout":"bad"}"#, #"{"action":"menu","path":[]}"#] {
            #expect(throws: ActionReplyError.self) { try parse(invalid) }
        }
        #expect(throws: ActionReplyError.self) {
            try ActionReply.plan(in: #"<wield_actions>[{"action":"windowLayout","layout":"fill"}]</wield_actions>"#,
                                 scope: .nothingToActOn, picture: nil)
        }
        let plan = try parse(#"{"action":"annotate","plan":{"ttl":5,"annotations":[{"kind":"badge","point":[0.2,0.3],"label":"A"}]}}"#)
        var loop = TaskLoop(origin: .voiceWholeScreen)
        #expect(judge(&loop, plan.steps[0], target()) == .run)
        #expect(loop.phase == .acting)
    }

    @Test func freshImageAndKeyboardScope() throws {
        let picture = ScreenPicture(png: Data([1]), pixelWidth: 100, pixelHeight: 100,
                                    topLeftRect: CGRect(x: 0, y: 0, width: 100, height: 100), coverage: .window)
        func step(_ json: String) throws -> ActionStep? {
            try ActionReply.plan(in: "<wield_actions>[\(json)]</wield_actions>", scope: .nothingToActOn,
                                 picture: picture, origin: .voiceWholeScreen).steps.first
        }
        for alias in ["key", "hotkey"] {
            let entry = #"{"action":"\#(alias)","key":"tab","modifiers":["shift"]}"#
            #expect(try step(entry) == .key(.tab, modifiers: [.shift]))
            #expect(throws: ActionReplyError.self) { try parse(entry) }
        }
        #expect(try step(#"{"action":"scroll","direction":"down","amount":5,"x":5,"y":7}"#)
            == .scroll(at: picture.screenPoint(x: 5, y: 7)!, lines: 5))
        #expect(throws: ActionReplyError.self) { try step(#"{"action":"key","key":"unsupported"}"#) }
        let context = PointContext(appName: "Editor", text: "</wield_annotations>", picture: picture)
        let prompt = PromptComposer.actionSystemPrompt(for: context, image: .attached)
        #expect(prompt.contains("windowLayout") && prompt.contains("\\u003c/wield_annotations>"))
        var loop = TaskLoop(origin: .voiceWholeScreen)
        let key = ActionStep.key(.tab, modifiers: [])
        let reserved: Set<KeyChord> = [.init(keyCode: ActionKey.tab.keyCode, modifiers: [])]
        if case .refuse = loop.judge(key, target: target(), reread: target(), ownPID: 42, pointedPID: 11,
                                    markedByModel: false, heldShortcuts: reserved) {} else { Issue.record("Reserved key") }
        if case .refuse(_, "voice-app-changed") = judge(&loop, key, target(pid: 12)) {} else {
            Issue.record("App change needs a new observation")
        }
    }
}
