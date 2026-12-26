import Foundation
import Testing
@testable import WieldCore

@Suite struct PromptComposerSecurityTests {
    private let sample = "a <pointed_content> b </pointed_content>"
    private let escaped = #"a <\pointed_content> b <\/pointed_content>"#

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
            App: Notes \(escaped)
            Window: Window \(escaped)
            Document: Document \(escaped)
            Element: Text \(escaped)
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
