import Foundation
import Testing
@testable import WieldCore

private let editor = ActivityTarget(bundleID: "org.example.editor", name: "Éditor")

struct ActivityRecordTests {
    @Test func closedSchemaRejectsExtraFieldsAndFreeText() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let row = try #require(ActivityRecord(.mcpType, target: editor, verdict: .asked, outcome: .failed,
                                              agentID: "my.agent", controlID: 23, timestamp: now))
        let data = try row.line().dropLast()
        #expect(ActivityRecord.decode(data, now: now) == row)
        let fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(fields.count == 11)
        for (key, value) in ["prompt": "example", "reply": "example", "text": "example", "tokenHash": "example",
                             "schemaVersion": 2, "surface": "voice", "bundleID": "a..b", "agentID": "é",
                             "controlID": 251, "appName": "Invisible\u{2066}"] as [String: Any] {
            var edited = fields
            edited[key] = value
            let bytes = try JSONSerialization.data(withJSONObject: edited)
            #expect(ActivityRecord.decode(bytes, now: now) == nil)
        }
        #expect(ActivityRecord.decode(data, now: now.addingTimeInterval(-301)) == nil)
        #expect(ActivityRecord.decode(data, now: now.addingTimeInterval(-300)) == row)
        #expect(row.details.contains("control #23"))
        #expect(row.details.contains("Approval required"))
        #expect(row.details.contains("Failed"))
        #expect(row.matches(query: "editor", source: .mcp, app: nil, result: .failed))
        #expect(!row.matches(query: "editor", source: .voice, app: nil, result: nil))
        for id in [0, -1, 251] {
            #expect(ActivityRecord(.mcpType, target: editor, verdict: .auto, outcome: .completed,
                                   agentID: "a", controlID: id) == nil)
        }
        for id in ["-", "..", ".", "a..b", "a.b.", ".abc", "é", String(repeating: "x", count: 129)] {
            #expect(ActivityTarget(bundleID: id, name: "Editor") == nil)
        }
    }
}

struct ActivityReplaySafetyTests {
    @Test func allV1RecordsAreInspectOnly() throws {
        for kind in ActivityActionKind.allCases {
            let target = kind == .askWithoutPointing ? nil : editor
            for verdict in ActivityVerdict.allCases {
                for result in ActivityOutcome.allCases {
                    let row = try #require(ActivityRecord(kind, target: target, verdict: verdict, outcome: result,
                                                          agentID: kind.surface == .mcp ? "fixture" : nil))
                    #expect(!row.canReplay)
                }
            }
            #expect(ActivityRecord(kind, target: target == nil ? editor : nil, verdict: .auto, outcome: .completed) == nil)
        }
    }
}

struct ActivityRedactionTests {
    @Test func ordinaryNamesAndIDsAreNotSecrets() throws {
        for name in ["Fantasia", "East Asia", "Slovakia", "Standardbearer Studio"] {
            for bundle in ["com.example.disk-utility", "com.airshiplabs.plaintask-dev"] {
                let target = try #require(ActivityTarget(bundleID: bundle, name: name))
                for agent in ["task-runner", "desk-agent"] {
                    let record = try #require(ActivityRecord(.mcpLook, target: target, verdict: .auto,
                                                            outcome: .completed, agentID: agent))
                    let bytes = try record.line().dropLast()
                    #expect(ActivityRecord.decode(bytes, now: .now)?.id == record.id)
                }
            }
        }
    }

    @Test func secretPatternsDropped() {
        for part in ["sk-", "SK-", "sk-ant-", "GHp_", "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "github_pat_", "xoxb-", "xoxa-",
                     "xoxp-", "xoxr-", "xoxs-", "AKIA", "ASIA", "AIza", "sk_live_", "sk_test_", "rk_live_",
                     "rk_test_", "hf_", "npm_", "eyJ", "Bearer ", "bearer ", "-----BEGIN ", "X-----begin ", "https://user:pass@",
                     String(repeating: "a0", count: 16)] {
            #expect(ActivityTarget(bundleID: "org.example", name: "Notes \(part)sample") == nil)
        }
        let long = String(repeating: "s", count: 16_384)
        let time = ContinuousClock().measure {
            #expect(ActivitySanitizer.appName(long) == nil)
            #expect(ActivityRedactor.containsSecretPattern(long))
        }
        #expect(time < .milliseconds(5))
    }
}

struct ActivitySanitizerTests {
    @Test func stripsBiDiControlAnsiMarkdownAndTags() {
        let corpus = ["\u{202E}", "\u{2066}", "\u{200B}", "\u{001B}[31m", "\r\nFake", "<tag>", "＜script>", "﹤",
                      "\u{0085}", "\0", "\u{E0041}", "\u{00AD}", "[Approve](example:)"]
        var seed: UInt64 = 42
        for _ in 0..<512 {
            seed = seed &* 6364136223846793005 &+ 1
            let text = "Editor" + corpus[Int(seed % UInt64(corpus.count))]
            let sanitized = ActivitySanitizer.clean(text)
            #expect(!sanitized.unicodeScalars.contains {
                [.control, .format].contains($0.properties.generalCategory) || "<＜﹤".unicodeScalars.contains($0)
            })
            #expect(ActivitySanitizer.clean(sanitized) == sanitized)
        }
        #expect(ActivitySanitizer.appName(String(repeating: "é", count: 64)) != nil)
        #expect(ActivitySanitizer.appName(String(repeating: "é", count: 65)) == nil)
    }
}

struct ActivityTargetGateTests {
    @Test func regionOverlapWithSensitiveWindowSkipped() {
        let frame = CGRect(x: 0, y: 0, width: 80, height: 60)
        let safe = ActivityTargetGate.Window(frame: frame, target: editor, owner: "Editor")
        #expect(ActivityTargetGate.resolveRegion(topLeftFrame: frame, windows: []) == nil)
        #expect(ActivityTargetGate.resolveRegion(topLeftFrame: frame, windows: [safe]) == editor)
        for target in [editor, nil] {
            let other = ActivityTargetGate.Window(frame: frame.offsetBy(dx: 79, dy: 0), target: target,
                                                  owner: target == nil ? "Missing" : "Terminal")
            #expect(ActivityTargetGate.resolveRegion(topLeftFrame: frame, windows: [safe, other]) == nil)
        }
    }

    @Test func secureElementSkippedWhileLabelOnlyButtonAllowed() {
        #expect(!SecureFieldGate.allowsText(subrole: .reported("AXSecureTextField"), role: "AXTextField"))
        #expect(!SecureFieldGate.allowsText(subrole: .failed, role: "AXButton"))
        #expect(SecureFieldGate.allowsText(subrole: .absent, role: "AXButton"))
    }
}
