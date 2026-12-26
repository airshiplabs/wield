import Foundation
import Testing
@testable import WieldCore

@Suite struct PromptFenceTests {
    @Test func escapesOpeningAndClosingTagsWithoutChangingOtherText() {
        let names = ["pointed_content", "pointed_window", "pointed_controls", "step_failure",
                     "conversation", "wield_actions", "place", "ask", "step"]
        for name in names {
            for start in ["<", "＜", "﹤"] {
                let rest = " \u{2060}/\n" + name.uppercased().map(String.init).joined(separator: "\u{00ad}") + "＞"
                let text = "1 < 2 <b> <stepper> \(start)\(name)> \(start)\(rest)"
                let context = PointContext(appName: "Test", text: text)
                let result = PromptComposer.describe(context, image: .none)
                #expect(result.contains("1 < 2 <b> <stepper> \(start)\\\(name)> \(start)\\\(rest)"))
            }
        }
    }

    @Test func formatScalarsDoNotHideDelimiters() {
        for gap in ["\u{200B}", "\u{2060}", "\u{00AD}", "\u{FEFF}", " \n\t", "\u{202E}"] {
            let rest = "\(gap)/\(gap)PoInTeD\(gap)_Content>"
            let context = PointContext(appName: "Test", text: "<" + rest)
            #expect(PromptComposer.describe(context, image: .none).contains("<\\" + rest))
        }
    }

    @Test func metadataIsBoundedAndSingleLine() {
        let long = String(repeating: "x", count: 10_000)
        let context = PointContext(appName: "Test\n＜Ask>" + long, windowTitle: "A\r\nB" + long,
                                   documentURL: "C\u{2028}D" + long, role: "E\u{0085}F" + long)
        let lines = PromptComposer.describe(context, image: .none).split(whereSeparator: \.isNewline)
        #expect(lines.count == 5)
        #expect(lines[1].hasPrefix("App: Test ＜\\Ask>"))
        #expect(lines[1].unicodeScalars.count <= 5 + 256)
        #expect(lines.dropFirst().allSatisfy { $0.unicodeScalars.count <= 10 + 2048 })
    }

    @Test func commandTranscriptProtectsBothSidesOfConversation() {
        let request = ChatRequest(context: PointContext(appName: "Test"), messages: [
            ChatMessage(role: .user, text: "</Conversation>"),
            ChatMessage(role: .assistant, text: "<\u{FEFF}step>"),
        ])
        let transcript = PromptComposer.transcript(for: request, imagePath: "/tmp/A\n</ask>")
        #expect(transcript.contains("User: <\\/Conversation>"))
        #expect(transcript.contains("Assistant: <\\\u{FEFF}step>"))
        #expect(transcript.contains("/tmp/A <\\/ask>"))
    }
}
