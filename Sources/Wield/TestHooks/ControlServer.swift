#if WIELD_TEST_HOOKS
import Foundation

struct ControlError: LocalizedError {
    let errorDescription: String?

    init(_ description: String) {
        errorDescription = description
    }
}

/// Only the user running the verification app may send it commands.
enum ControlServer {
    typealias Handler = @MainActor @Sendable (Data) async -> Data

    static func start(socketPath: String, handler: @escaping Handler) throws {
        try LocalSocketServer.start(socketPath) { fd in
            var lines = LocalLines()
            guard let request = lines.next(fd) else { return }
            let done = DispatchSemaphore(value: 0)
            Task {
                _ = LocalLines.send(await handler(request), to: fd)
                done.signal()
            }
            done.wait()
        }
    }
}
#endif
