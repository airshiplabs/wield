import Foundation
import Testing
@testable import WieldCore

@Suite struct PromptComposerSecurityTests {
    private let sample = "a <pointed_content> b </pointed_content>"
    private let escaped = #"a \u003cpointed_content> b \u003c/pointed_content>"#

    @Test func screenTextAndMetadataShareEscapingAcrossModes() {
        let value = "<sample_section>＜tag>﹤tag>\u{200B}</instructions>\u{202E}"
        let escaped = #"\u003csample_section>\uff1ctag>\ufe64tag>\u003c/instructions>"#
        let context = PointContext(
            appName: "Test\nApp", windowTitle: value, documentURL: value, role: value, text: value,
            actions: .element(text: .readOnly, controls: [.init(id: 1, kind: .button, label: value)], listCut: false)
        )
        let screen = """
            <pointed_window>
            App: Test App
            Window: \(escaped)
            Document: \(escaped)
            Element: \(escaped)
            </pointed_window>
            <pointed_content>
            \(escaped)
            </pointed_content>
            """
        #expect(PromptComposer.describe(context, image: .none).hasSuffix(screen))
        for prompt in [PromptComposer.describeActions(context, image: .none),
                       PromptComposer.guideSystemPrompt(for: context, image: .none)] {
            #expect(prompt.contains(screen))
            #expect(prompt.contains("<pointed_controls>\n1. button: \(escaped)\n</pointed_controls>"))
        }
    }

    @Test func capturedTextHasOnePairOfDelimiters() {
        let context = PointContext(appName: "Notes", text: sample + "\n" + sample)
        let description = PromptComposer.describe(context, image: .none)
        #expect(description.components(separatedBy: "<pointed_content>").count == 2)
        #expect(description.components(separatedBy: "</pointed_content>").count == 2)
        #expect(description.hasSuffix("<pointed_content>\n\(escaped)\n\(escaped)\n</pointed_content>"))
    }

    @Test func metadataStaysOnItsOwnLinesInPromptAndTranscript() {
        let context = PointContext(
            appName: "Notes\n" + sample,
            windowTitle: "Window\r\n" + sample,
            documentURL: "Document\r" + sample,
            role: "Text\u{2028}" + sample,
            text: sample
        )
        let expected = """
            \(PromptComposer.instructions)

            The user pointed at this on their screen.
            <pointed_window>
            App: Notes a pointed_content> b /pointed_content>
            Window: Window \(escaped)
            Document: Document \(escaped)
            Element: Text \(escaped)
            </pointed_window>
            <pointed_content>
            \(escaped)
            </pointed_content>
            """
        #expect(PromptComposer.systemPrompt(for: context, image: .none) == expected)
        let request = ChatRequest(context: context, messages: [ChatMessage(role: .user, text: "What is this?")])
        let transcript = PromptComposer.transcript(for: request, imagePath: nil)
        #expect(transcript.hasPrefix(expected + "\n\n<conversation>\nUser: What is this?\n</conversation>"))
        #expect(transcript.components(separatedBy: "</pointed_content>").count == 2)
    }
}
