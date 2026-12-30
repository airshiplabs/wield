import Foundation

extension StepRisk {
    /// Menu actions always require a physical confirmation for this exact path.
    public static func menuApproval(path: [String], bundle: String, target: StepTarget) -> Verdict {
        guard target.appPID > 0, target.appPID != getpid(), !target.isSecure, target.place != .unread,
              !SensitiveApps.contains(target), target.bundleIdentifier == bundle, ActionReply.validID(bundle),
              ActionReply.validName(target.appName), (2...16).contains(path.count),
              path.allSatisfy(ActionReply.validName) else {
            return .refuse(reason: "Get a new view of the window before acting.", check: "menu-target")
        }
        if path.contains(where: { MenuCommand(title: $0).requiresHardwareApproval }) {
            return .ask(reason: "This menu command may be destructive. " + onlyThisStep)
        }
        return .ask(reason: onlyThisStep)
    }
}
