import ApplicationServices

public enum SecureFieldGate {
    /// Check on every read. A control can change its subrole while pointed at.
    public static func allowsText(of element: AXUIElement) -> Bool {
        allowsText { name in
            var value: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(element, name as CFString, &value)
            return (status, value as? String)
        }
    }

    static func allowsText(read: (String) -> (AXError, String?)) -> Bool {
        let (status, subrole) = read(kAXSubroleAttribute)
        switch status {
        case .success:
            guard let subrole, !subrole.isEmpty else { return false }
            return subrole != kAXSecureTextFieldSubrole
        case .noValue, .attributeUnsupported:
            // AppKit also omits AXSubrole on static text and multiline text areas.
            let (roleStatus, role) = read(kAXRoleAttribute)
            guard roleStatus == .success, let role, !role.isEmpty else { return false }
            return role != kAXTextFieldRole && role != kAXComboBoxRole
        default:
            return false
        }
    }
}
