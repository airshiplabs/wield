import AppKit
import ApplicationServices
import WieldCore

extension ElementReader {
    private static let nodeLimit = 400
    private static let depthLimit = 15
    private static let emptyLeafParentLimit = 3
    private static let snippetNodeLimit = 12
    private static let snippetDepthLimit = 4

    func describe(_ element: AXUIElement, pid: pid_t) -> HoverTarget? {
        let names = [kAXRoleAttribute, kAXPositionAttribute, kAXSizeAttribute]
        var raw: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(
            element,
            names as CFArray,
            AXCopyMultipleAttributeOptions(rawValue: 0),
            &raw
        )
        guard error == .success, let values = raw as? [Any], values.count == names.count else {
            return nil
        }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard
            let position = axValue(values[1]), AXValueGetValue(position, .cgPoint, &origin),
            let extent = axValue(values[2]), AXValueGetValue(extent, .cgSize, &size),
            size.width > 0, size.height > 0
        else { return nil }
        var fragments: [String] = []
        var visited = 0
        collectSnippetFragments(from: element, depth: 0, visited: &visited, into: &fragments)
        return HoverTarget(
            element: AXElementBox(element: element),
            pid: pid,
            topLeftFrame: CGRect(origin: origin, size: size),
            role: values[0] as? String,
            snippet: TextFlattening.snippet(joining: fragments, limit: Self.snippetLimit)
        )
    }

    func children(of element: AXUIElement) -> [AXUIElement] {
        copy(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private func collectSnippetFragments(
        from element: AXUIElement,
        depth: Int,
        visited: inout Int,
        into fragments: inout [String]
    ) {
        guard
            depth <= Self.snippetDepthLimit,
            visited < Self.snippetNodeLimit,
            fragments.reduce(0, { $0 + $1.count }) < Self.snippetLimit * 2
        else { return }
        if depth > 0 { visited += 1 }
        guard canReadText(element) else { return }
        for attribute in [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute] {
            guard let text = string(element, attribute), !text.allSatisfy(\.isWhitespace) else { continue }
            fragments.append(text)
            if depth > 0 || TextFlattening.hasWords(text) { return }
            break
        }
        for child in children(of: element) {
            collectSnippetFragments(from: child, depth: depth + 1, visited: &visited, into: &fragments)
        }
    }

    func readableText(of element: AXUIElement, paragraph: String?) -> String? {
        guard canReadText(element) else { return nil }
        if let paragraph { return paragraph }
        if let selected = string(element, kAXSelectedTextAttribute), !selected.isEmpty {
            return TextFlattening.flatten([selected], limit: Self.textLimit)
        }
        var current = element
        for _ in 0...Self.emptyLeafParentLimit {
            var fragments: [String] = []
            var visited = 0
            // Never substitute a parent's text for a field we couldn't read.
            guard collectText(from: current, depth: 0, visited: &visited, into: &fragments) else { return nil }
            if let text = TextFlattening.flatten(fragments, limit: Self.textLimit) { return text }
            guard
                let parent = self.element(current, kAXParentAttribute),
                string(parent, kAXRoleAttribute) != kAXWindowRole,
                string(parent, kAXRoleAttribute) != kAXApplicationRole
            else { return nil }
            current = parent
        }
        return nil
    }

    private func collectText(
        from element: AXUIElement,
        depth: Int,
        visited: inout Int,
        into fragments: inout [String]
    ) -> Bool {
        guard depth <= Self.depthLimit, visited < Self.nodeLimit else { return false }
        visited += 1
        guard canReadText(element) else { return false }
        let value = string(element, kAXValueAttribute)
        if let title = string(element, kAXTitleAttribute) { fragments.append(title) }
        if let value { fragments.append(value) }
        if let description = string(element, kAXDescriptionAttribute) { fragments.append(description) }
        for child in children(of: element) {
            _ = collectText(from: child, depth: depth + 1, visited: &visited, into: &fragments)
        }
        return true
    }

    // Recheck each time. A field can become secure between hover and capture.
    func canReadText(_ element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let subrole: SecureFieldGate.Subrole = switch AXUIElementCopyAttributeValue(
            element, kAXSubroleAttribute as CFString, &value
        ) {
        case .success: .reported(value as? String)
        case .noValue, .attributeUnsupported: .absent
        default: .failed
        }
        return SecureFieldGate.allowsText(subrole: subrole, role: string(element, kAXRoleAttribute))
    }

    func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    func parameterized(
        _ element: AXUIElement,
        _ attribute: String,
        _ parameter: CFTypeRef
    ) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            attribute as CFString,
            parameter,
            &value
        )
        return error == .success ? value : nil
    }

    func range(_ value: CFTypeRef?) -> CFRange? {
        var result = CFRange()
        guard let value, let boxed = axValue(value), AXValueGetValue(boxed, .cfRange, &result) else {
            return nil
        }
        return result
    }

    func string(_ element: AXUIElement, _ attribute: String) -> String? {
        copy(element, attribute) as? String
    }

    func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copy(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    func axValue(_ value: Any) -> AXValue? {
        let reference = value as CFTypeRef
        guard CFGetTypeID(reference) == AXValueGetTypeID() else { return nil }
        return (reference as! AXValue)
    }
}
