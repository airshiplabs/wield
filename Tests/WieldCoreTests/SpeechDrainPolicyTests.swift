import Testing
import WieldCore

@Suite struct SpeechDrainPolicyTests {
    @Test func lateResultsCanOnlySupplyDrafts() {
        #expect(SpeechDrainPolicy.grace == .milliseconds(650))
        #expect(SpeechDrainPolicy.result(final: "final", partial: "draft", elapsed: .milliseconds(649)) == .final("final"))
        #expect(SpeechDrainPolicy.result(final: "late", partial: "draft", elapsed: .milliseconds(650)) == .draft("draft"))
        #expect(SpeechDrainPolicy.result(final: nil, partial: "partial", elapsed: .seconds(2)) == .draft("partial"))
        #expect(SpeechDrainPolicy.result(final: " ", partial: "", elapsed: .zero) == .empty)
    }
}
