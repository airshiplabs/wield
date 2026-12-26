import Testing
import WieldCore

@Test(arguments: ["0.0.0", "0.1.0", "10.200.301", "1.2.3456789012345678901234567890"])
func versionRoundTrip(_ value: String) {
    #expect(AppVersion(value)?.description == value)
}

@Test(arguments: [
    "", "1", "1.2", ".2.3", "1..3", "1.2.", "1.2.3.4", "01.2.3", "1.02.3", "1.2.03",
    "v1.2.3", "1.2.3-beta", "1.2.3+build", "1.2.3\n", "1.2.３", " 1.2.3", "-1.2.3",
])
func invalidVersion(_ value: String) {
    #expect(AppVersion(value) == nil)
}
