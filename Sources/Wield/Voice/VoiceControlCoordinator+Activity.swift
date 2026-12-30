import AppKit
import WieldCore

@MainActor struct VoiceActivity {
    let controller: ActivityController
    let token: UInt64
    let target: ActivityTarget

    init?(_ controller: ActivityController, _ token: UInt64, bundle: String?, name: String?) {
        guard let target = ActivityTarget(bundleID: bundle, name: name) else { return nil }
        self.controller = controller
        self.token = token
        self.target = target
    }

    func planEnded(_ guide: Bool, _ outcome: ActivityOutcome) {
        let now = controller.clock()
        controller.record(ActivityRecord(guide ? .voiceGuide : .voiceAct, target: target,
            verdict: outcome == .completed ? .auto : .notApplicable, outcome: outcome, timestamp: now, now: now), token: token)
    }

    func finish(_ step: ActionStep, _ verdict: ActivityVerdict, _ outcome: ActivityOutcome) {
        let kind: ActivityActionKind
        switch step {
        case .windowLayout: kind = .voiceWindowLayout
        case .menu: kind = .voiceMenu
        case let .openApp(bundle, name), let .focusApp(bundle, name):
            guard ActivityTarget(bundleID: bundle, name: name) != nil else { return }
            kind = .voiceSwitchApp
        case .key: kind = .voiceShortcut
        case .scroll: kind = .voiceScroll
        case .annotate: kind = .voiceAnnotate
        default: kind = .voiceAct
        }
        let now = controller.clock()
        controller.record(ActivityRecord(kind, target: target, verdict: verdict,
                                         outcome: outcome, timestamp: now, now: now), token: token)
    }
}

extension VoiceControlCoordinator {
    var front: pid_t? {
        #if WIELD_TEST_HOOKS
        if let fixture {
            return SensitiveApps.contains(bundleIdentifier: fixture.bundleID, name: "Editor") ? nil : fixture.front
        }
        #endif
        guard Desktop.allowsLiveInput, let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier, !app.isTerminated,
              let id = app.bundleIdentifier, !id.isEmpty, let name = app.localizedName, !name.isEmpty,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }),
              !name.allSatisfy(\.isWhitespace), !SensitiveApps.contains(bundleIdentifier: id, name: name) else { return nil }
        return app.processIdentifier
    }

    func voiceActivity() -> VoiceActivity? {
        guard let token = state.activity.token, let pid = source, pid == front else { return nil }
        #if WIELD_TEST_HOOKS
        if let fixture {
            return VoiceActivity(state.activity, token, bundle: fixture.bundleID, name: "Editor")
        }
        #endif
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { return nil }
        return VoiceActivity(state.activity, token, bundle: app.bundleIdentifier, name: app.localizedName)
    }
}
