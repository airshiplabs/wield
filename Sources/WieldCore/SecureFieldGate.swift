public enum SecureFieldGate {
    public enum Subrole {
        case reported(String?)
        case absent
        case failed
    }

    public static func allowsText(subrole: Subrole, role: @autoclosure () -> String?) -> Bool {
        switch subrole {
        case let .reported(value):
            guard let value, !value.isEmpty else { return false }
            return value != "AXSecureTextField"
        case .absent:
            // Ordinary text fields can omit the optional subrole.
            guard let role = role() else { return false }
            return !role.isEmpty
        case .failed:
            return false
        }
    }
}
