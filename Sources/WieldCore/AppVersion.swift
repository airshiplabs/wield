/// The tag without its "v", shared by both bundle versions and the appcast.
public struct AppVersion: LosslessStringConvertible, Equatable, Sendable {
    public let description: String

    public init?(_ version: String) {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ part in
            !part.isEmpty && (part == "0" || part.first != "0")
                && part.utf8.allSatisfy { (48...57).contains($0) }
        }) else { return nil }
        description = version
    }
}
