import Testing
import WieldCore

@Suite struct HardwareClickGateTests {
    private struct Source: EventSourceProviding {
        var processID: Int64? = 0
        var isHardwareSource = true
        var isDownInSession = true
        var isDownOnDevice = true
    }

    @Test func hardwareNeedsBothStates() {
        #expect(HardwareClickGate.accepts(Source()))
        #expect(!HardwareClickGate.accepts(Source(isDownInSession: false)))
        #expect(!HardwareClickGate.accepts(Source(isDownOnDevice: false)))
        #expect(!HardwareClickGate.accepts(Source(isHardwareSource: false)))
    }

    @Test func neitherForeignNorOwnPostsApprove() {
        let ownPID: Int64 = 43
        for pid in [42, ownPID] {
            #expect(!HardwareClickGate.accepts(Source(processID: pid)))
        }
    }

    @Test func unknownSourceFailsClosed() {
        #expect(!HardwareClickGate.accepts(nil))
        #expect(!HardwareClickGate.accepts(Source(processID: nil)))
        #expect(!HardwareClickGate.accepts(Source(processID: -1)))
    }

    @Test func onlyOwnMarkedInputSkipsPause() {
        #expect(!HardwareClickGate.shouldPause(processID: 43, ownPID: 43, marked: true))
        #expect(HardwareClickGate.shouldPause(processID: 43, ownPID: 43, marked: false))
        for pid: Int64? in [0, 42, nil] {
            #expect(HardwareClickGate.shouldPause(processID: pid, ownPID: 43, marked: true))
        }
    }
}
