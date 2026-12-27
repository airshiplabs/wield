import Testing
import WieldCore

@Suite struct WakeWordDetectorTests {
    @Test func acceptsOnlyTheWholePhraseOncePerUtterance() {
        var detector = WakeWordDetector(phrase: "Hey Wield")
        #expect(detector.matches("hey wielding", at: .zero, speaking: false) == false)
        #expect(detector.matches("say hey wield", at: .zero, speaking: false) == false)
        #expect(detector.matches("hey wield open Notes", at: .zero, speaking: false) == false)
        #expect(detector.matches(" HEY,   Wield!", at: .zero, speaking: false) == true)
        #expect(detector.matches("hey wield", at: .seconds(5), speaking: false) == false)
        detector.nextUtterance()
        #expect(detector.matches("hey wield", at: .seconds(5), speaking: false) == true)
    }

    @Test func suppressesPlaybackAndCoolingDown() {
        var detector = WakeWordDetector(phrase: "Wield")
        #expect(detector.matches("wield", at: .zero, speaking: true) == false)
        #expect(detector.matches("wield", at: .seconds(3), speaking: false) == false)
        detector.nextUtterance()
        #expect(detector.matches("wield", at: .seconds(4), speaking: false) == true)
        detector.nextUtterance()
        #expect(detector.matches("wield", at: .seconds(5), speaking: false) == false)
        detector.nextUtterance()
        #expect(detector.matches("wield", at: .seconds(6), speaking: false) == true)
        var empty = WakeWordDetector(phrase: "...")
        #expect(empty.matches(" ", at: .seconds(6), speaking: false) == false)
    }
}
