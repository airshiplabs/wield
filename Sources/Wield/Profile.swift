import CryptoKit
import Foundation

enum Profile {
    static var directory: URL {
        #if WIELD_TEST_HOOKS
        if let verifyDirectory { return verifyDirectory.appendingPathComponent("profile") }
        #endif
        return UserDefaults.standard.string(forKey: "SupportDirectory")
            .map { URL(fileURLWithPath: $0) }
            ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Wield")
    }

    static var defaultsDomain: String {
        #if WIELD_TEST_HOOKS
        if verifyDirectory != nil { return "com.airshiplabs.wield.verify" }
        #endif
        if UserDefaults.standard.string(forKey: "SupportDirectory") != nil {
            let hash = SHA256.hash(data: Data(directory.standardizedFileURL.path.utf8))
            return "com.airshiplabs.wield.support." + hash.prefix(16).map { String(format: "%02x", $0) }.joined()
        }
        return Bundle.main.bundleIdentifier ?? Log.subsystem
    }

    static var defaults: UserDefaults {
        let domain = defaultsDomain
        if domain == Bundle.main.bundleIdentifier { return .standard }
        guard let isolated = UserDefaults(suiteName: domain) else { preconditionFailure("Unavailable defaults suite") }
        return isolated
    }

    static var keychainService: String {
        #if WIELD_TEST_HOOKS
        if verifyDirectory != nil { return "com.airshiplabs.wield.verify" }
        #endif
        return Log.subsystem
    }

    #if WIELD_TEST_HOOKS
    static let verifyDirectory = ProcessInfo.processInfo.environment["WIELD_VERIFY_DIR"]
        .map { URL(fileURLWithPath: $0, isDirectory: true) }
    #endif
}
