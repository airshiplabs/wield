import AppKit
import ApplicationServices
import WieldCore

extension ElementReader {
    private static let paragraphReadRadius = 2 * textLimit

    enum EditFinding {
        case range(EditTarget)
        case tooLong
        case notEditable
    }

    func findEdit(for target: HoverTarget) -> EditFinding {
        let pointed = target.element.element
        guard let element = editableElement(from: pointed), canReadText(element),
              let count = (copy(element, kAXNumberOfCharactersAttribute) as? Int) ?? fieldValue(element)?.utf16.count,
              count >= 0, count <= Int(Int32.max), canReadText(element) else {
            return .notEditable
        }
        let paragraph = CFEqual(element, pointed)
            ? target.pointedIndex.flatMap { self.paragraph(around: $0, in: element, valueLength: count) }
            : nil
        let selection = selectionRange(element, length: count).flatMap { $0.length > 0 ? $0 : nil }
        guard target.pointedIndex == nil || paragraph != nil, !target.isSelection || selection != nil else {
            return .notEditable
        }

        let editRange: NSRange
        switch (paragraph, selection) {
        case let (nil, selected?):
            editRange = selected
        case let (.range(found)?, selected?) where NSIntersectionRange(found, selected).length > 0,
             let (.cut(found)?, selected?) where NSIntersectionRange(found, selected).length > 0:
            editRange = selected
        case let (.range(found)?, _):
            editRange = found
        case (.cut?, _):
            return .tooLong
        case (nil, nil):
            guard count <= Self.textLimit else { return .tooLong }
            editRange = NSRange(location: 0, length: count)
        }

        guard editRange.length <= Self.textLimit else { return .tooLong }
        let around = FieldSnapshot.readRange(around: editRange, fieldLength: count)
        guard
            let read = text(of: element, in: around),
            let snapshot = FieldSnapshot(read: read, in: around, around: editRange, fieldLength: count),
            let text = snapshot.text(in: editRange)
        else { return .notEditable }
        let trimmed = TextFlattening.trimmedRange(text, location: editRange.location)
        let length = trimmed.text.utf16.count
        guard length <= Self.textLimit else { return .tooLong }
        return .range(EditTarget(
            element: AXElementBox(element: element),
            range: NSRange(location: trimmed.location, length: length),
            original: trimmed.text,
            snapshot: snapshot
        ))
    }

    private func paragraph(around index: Int, in element: AXUIElement, valueLength: Int) -> EditRange.Paragraph? {
        let start = max(0, index - Self.paragraphReadRadius)
        let end = min(valueLength, index + Self.paragraphReadRadius)
        guard end > start, let read = text(of: element, in: NSRange(location: start, length: end - start)) else {
            return nil
        }
        return EditRange.paragraph(around: index, in: read, textStart: start, valueLength: valueLength)
    }

    private func editableElement(from pointed: AXUIElement) -> AXUIElement? {
        var current = pointed
        for _ in 0...Self.editAncestorLimit {
            guard canReadText(current) else { return nil }
            if isEditable(current) { return current }
            guard
                let parent = element(current, kAXParentAttribute),
                string(parent, kAXRoleAttribute) != kAXWindowRole,
                string(parent, kAXRoleAttribute) != kAXApplicationRole
            else { return nil }
            current = parent
        }
        return nil
    }

    /// A field whose subrole Wield could not read is not editable here, since it could be a
    /// password field.
    func isEditable(_ element: AXUIElement) -> Bool {
        canReadText(element) && (isSettable(element, kAXValueAttribute) || isSettable(element, kAXSelectedTextAttribute))
    }

    func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success
            && settable.boolValue
    }

    private func text(of element: AXUIElement, in range: NSRange) -> String? {
        var wanted = CFRange(location: range.location, length: range.length)
        if
            canReadText(element), let wantedValue = AXValueCreate(.cfRange, &wanted),
            let text = parameterized(element, kAXStringForRangeParameterizedAttribute, wantedValue) as? String
        {
            return text
        }
        guard let value = fieldValue(element) as NSString?, NSMaxRange(range) <= value.length else {
            return nil
        }
        return value.substring(with: range)
    }

    func fieldValue(_ node: AXUIElement) -> String? {
        guard case let .value(value) = read(node, kAXValueAttribute) else { return nil }
        return value as? String
    }

    func selectionRange(_ node: AXUIElement, length: Int) -> NSRange? {
        guard canReadText(node), let found = range(copy(node, kAXSelectedTextRangeAttribute)),
              found.location >= 0, found.location <= length,
              found.length >= 0, found.length <= length - found.location else { return nil }
        return NSRange(location: found.location, length: found.length)
    }

    #if WIELD_TEST_HOOKS
    /// Exercise Act reads on the same fixture fields as the secure-read detector,
    /// without enabling any actions or sending the extra data to the model.
    func verifyActField(_ target: HoverTarget) {
        let node = target.element.element
        guard let app = allowedApp(for: node, pid: target.pid) else { preconditionFailure("Missing fixture app") }
        let secure = string(node, kAXSubroleAttribute) == kAXSecureTextFieldSubrole
        let found = describeAction(node, kind: .textField, app: app).description
        let scan = scanControls(from: node, app: app)
        let captured = actionCapture(target)
        precondition(found.isSecure == secure && scan.controls.first?.isSecure == secure)
        if secure {
            precondition(found.labels.isEmpty && scan.targets.isEmpty && captured == nil && fieldValue(node) == nil)
        } else {
            guard let captured, let snapshot = captured.edit?.snapshot, let value = fieldValue(node) else {
                preconditionFailure("Missing ordinary field snapshot")
            }
            precondition(snapshot.isHeld(by: value))
            precondition(describeAction(node, kind: nil, app: app).description.takesText)
            precondition(unchanged(describeAction(node, kind: .textField, app: app), step: .replace(text: ""), in: captured))
        }
        Log.app.notice("act-field checked secure=\(secure, privacy: .public)")
    }
    #endif
}
