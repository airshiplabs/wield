import Foundation

enum ActivityRedactor {
    private static let markers = [
        "sk-", "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "github_pat_", "xoxb-", "xoxa-", "xoxp-",
        "xoxr-", "xoxs-", "sk_live_", "sk_test_", "rk_live_", "rk_test_",
        "hf_", "npm_", "bearer ",
    ]

    private static let exact = ["AKIA", "ASIA", "AIza", "eyJ"]
    private static let width = (markers + exact).map(\.count).max() ?? 0

    static func containsSecretPattern(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        guard scalars.prefix(257).count <= 256 else { return true }
        if value.contains("://") || value.lowercased().contains("-----begin ") { return true }
        var run = 0
        var boundary = true
        for index in scalars.indices {
            let scalar = scalars[index]
            run = scalar.isASCII && scalar.properties.isHexDigit ? run + 1 : 0
            if run >= 32 { return true }
            if boundary {
                let token = String(scalars[index...].prefix(width))
                if exact.contains(where: token.hasPrefix) || markers.contains(where: token.lowercased().hasPrefix) {
                    return true
                }
            }
            boundary = !CharacterSet.alphanumerics.contains(scalar)
        }
        return false
    }
}

enum ActivitySanitizer {
    static func clean(_ value: String) -> String {
        var result = ""
        var space = false
        for scalar in value.unicodeScalars {
            if scalar.properties.isWhitespace {
                space = !result.isEmpty
                continue
            }
            guard ![.control, .format, .surrogate, .unassigned].contains(scalar.properties.generalCategory),
                  !"<＜﹤".unicodeScalars.contains(scalar) else { continue }
            if space { result.append(" ") }
            space = false
            result.unicodeScalars.append(scalar)
        }
        return result
    }

    static func appName(_ value: String) -> String? {
        guard value.unicodeScalars.prefix(65).count <= 64 else { return nil }
        let clean = clean(value)
        guard !clean.isEmpty, !ActivityRedactor.containsSecretPattern(clean) else { return nil }
        return clean
    }
}

public struct ActivityTarget: Sendable, Equatable {
    public let bundleID: String
    public let appName: String

    public init?(bundleID: String?, name: String?) {
        guard let bundleID, (1...128).contains(bundleID.utf8.count), bundleID != "-",
              !bundleID.hasPrefix("."), !bundleID.hasSuffix("."), !bundleID.contains(".."),
              bundleID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || ".-".contains($0)) }),
              !ActivityRedactor.containsSecretPattern(bundleID),
              let name, let appName = ActivitySanitizer.appName(name),
              !SensitiveApps.contains(bundleIdentifier: bundleID, name: name),
              !SensitiveApps.contains(bundleIdentifier: bundleID, name: appName) else { return nil }
        self.bundleID = bundleID
        self.appName = appName
    }
}

public enum ActivityTargetGate {
    public struct Window {
        let frame: CGRect
        let target: ActivityTarget?
        public init(frame: CGRect, target: ActivityTarget?, owner: String?) {
            self.frame = frame
            if let owner, ActivityTarget(bundleID: target?.bundleID, name: owner) == nil {
                self.target = nil
            } else {
                self.target = target
            }
        }
    }

    public static func resolveRegion(topLeftFrame: CGRect, windows: [Window]) -> ActivityTarget? {
        var first: ActivityTarget?
        for window in windows where window.frame.intersects(topLeftFrame) {
            guard let target = window.target else { return nil }
            if first == nil { first = target }
        }
        return first
    }
}
