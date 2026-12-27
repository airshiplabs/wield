/// Evidence for the current approval gesture. Missing facts never count as consent.
public protocol EventSourceProviding {
    var processID: Int64? { get }
    var isHardwareSource: Bool { get }
    var isDownInSession: Bool { get }
    var isDownOnDevice: Bool { get }
}

public enum HardwareClickGate {
    /// PID zero is the system input path. No application, including Wield, can
    /// approve by posting its own events. Session state alone includes posted input.
    public static func accepts(_ source: (any EventSourceProviding)?) -> Bool {
        guard let source, source.processID == 0, source.isHardwareSource else { return false }
        return source.isDownInSession && source.isDownOnDevice
    }

    /// Pause on uncertain input too. Only our own marked posts are exempt.
    public static func shouldPause(processID: Int64?, ownPID: Int64, marked: Bool) -> Bool {
        !(ownPID > 0 && processID == ownPID && marked)
    }
}
