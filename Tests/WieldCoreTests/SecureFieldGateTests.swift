import ApplicationServices
import Testing
@testable import WieldCore

@Suite struct SecureFieldGateTests {
    @Test func missingSubroleRequiresAKnownRole() {
        for role in [kAXStaticTextRole, kAXTextAreaRole, "AXWebArea", kAXTextFieldRole, kAXComboBoxRole] {
            #expect(SecureFieldGate.allowsText(subrole: .absent, role: role))
        }
        #expect(!SecureFieldGate.allowsText(subrole: .absent, role: nil))
        #expect(!SecureFieldGate.allowsText(subrole: .absent, role: ""))
    }

    @Test func errorsAndMalformedRepliesDenyReads() {
        #expect(!SecureFieldGate.allowsText(subrole: .failed, role: kAXTextFieldRole))
        #expect(!SecureFieldGate.allowsText(subrole: .reported(nil), role: kAXTextFieldRole))
        #expect(!SecureFieldGate.allowsText(subrole: .reported(""), role: kAXTextFieldRole))
    }

    @Test func transitionToSecureStopsReadsBeforeTheyReachTheTranscript() {
        let probe = "Wield fixture sample"
        var subrole = "AXSearchField"
        var valueReads = 0
        func capture() -> String? {
            guard SecureFieldGate.allowsText(subrole: .reported(subrole), role: kAXTextFieldRole) else { return nil }
            valueReads += 1
            return subrole == kAXSecureTextFieldSubrole ? probe : "Visible"
        }
        #expect(capture() == "Visible")
        subrole = kAXSecureTextFieldSubrole
        let context = PointContext(appName: "Fixture", role: "secure text field", text: capture())
        #expect(valueReads == 1)
        #expect(context.text == nil)
        let transcript = PromptComposer.transcript(for: ChatRequest(context: context, messages: []), imagePath: nil)
        #expect(transcript.contains("Element: secure text field"))
        #expect(!transcript.contains(probe))
    }
}
