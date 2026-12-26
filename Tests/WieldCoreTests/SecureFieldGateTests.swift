import ApplicationServices
import Foundation
import Testing
@testable import WieldCore

@Suite struct SecureFieldGateTests {
    @Test func missingSubroleRequiresAKnownNonFieldRole() {
        for status in [AXError.noValue, .attributeUnsupported] {
            for role in [kAXStaticTextRole, kAXTextAreaRole, "AXWebArea"] {
                #expect(SecureFieldGate.allowsText { name in
                    name == kAXSubroleAttribute ? (status, nil) : (.success, role)
                })
            }
            for role in [kAXTextFieldRole, kAXComboBoxRole, "", nil] {
                #expect(!SecureFieldGate.allowsText { name in
                    name == kAXSubroleAttribute ? (status, nil) : (.success, role)
                })
            }
        }
    }

    @Test func errorsAndMalformedRepliesDenyReads() {
        for status in [AXError.cannotComplete, .invalidUIElement, .failure, .apiDisabled, .success] {
            #expect(!SecureFieldGate.allowsText { _ in (status, nil) })
        }
        #expect(!SecureFieldGate.allowsText { _ in (.success, "") })
        #expect(!SecureFieldGate.allowsText { _ in (.cannotComplete, "AXSearchField") })
    }

    @Test func transitionToSecureStopsReadsBeforeTheyReachTheTranscript() {
        let probe = "Wield fixture sample"
        var subrole = "AXSearchField"
        var reads = [String]()
        func capture() -> String? {
            guard SecureFieldGate.allowsText(read: { name in
                reads.append(name)
                return (.success, subrole)
            }) else { return nil }
            reads.append(kAXValueAttribute)
            return subrole == kAXSecureTextFieldSubrole ? probe : "Visible"
        }
        #expect(capture() == "Visible")
        subrole = kAXSecureTextFieldSubrole
        let context = PointContext(appName: "Fixture", role: "secure text field", text: capture())
        #expect(reads == [kAXSubroleAttribute, kAXValueAttribute, kAXSubroleAttribute])
        #expect(context.text == nil)
        let transcript = PromptComposer.transcript(for: ChatRequest(context: context, messages: []), imagePath: nil)
        #expect(transcript.contains("Element: secure text field"))
        #expect(!transcript.contains(probe))
    }
}
