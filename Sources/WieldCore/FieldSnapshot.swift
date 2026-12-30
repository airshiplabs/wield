import Foundation

public enum EditRange {
    public enum Paragraph: Sendable, Equatable {
        case range(NSRange)
        case cut(NSRange)
    }

    /// The paragraph around `index`, without its line end, in UTF-16 offsets of the whole value.
    /// `text` is a read of the value that starts at `textStart`. A paragraph that reaches an edge
    /// of the read that is not an edge of the value is `.cut`, with the part inside the read.
    public static func paragraph(around index: Int, in text: String, textStart: Int, valueLength: Int) -> Paragraph {
        let read = text as NSString
        let pointed = min(max(index - textStart, 0), max(read.length - 1, 0))
        let withLineEnd = read.paragraphRange(for: NSRange(location: pointed, length: 0))
        var end = NSMaxRange(withLineEnd)
        while end > withLineEnd.location, isLineEnd(read.character(at: end - 1)) { end -= 1 }
        let found = NSRange(location: textStart + withLineEnd.location, length: end - withLineEnd.location)
        let cutAtStart = withLineEnd.location == 0 && textStart > 0
        let cutAtEnd = end == read.length && textStart + read.length < valueLength
        return cutAtStart || cutAtEnd ? .cut(found) : .range(found)
    }

    private static func isLineEnd(_ unit: unichar) -> Bool {
        Unicode.Scalar(unit).map(CharacterSet.newlines.contains) ?? false
    }

    /// The edit range after a write of `newLength` UTF-16 units. `write` is the edit range
    /// itself (a replace) or an empty range (a type at the cursor).
    public static func afterWrite(edit: NSRange, write: NSRange, newLength: Int) -> NSRange {
        if write == edit { return NSRange(location: edit.location, length: newLength) }
        if write.location < edit.location { return NSRange(location: edit.location + newLength, length: edit.length) }
        if write.location <= NSMaxRange(edit) { return NSRange(location: edit.location, length: edit.length + newLength) }
        return edit
    }
}

/// What Wield read of a field around the text a `replace` writes over: the field's UTF-16
/// length, and its text from `contextRadius` units before that range to `contextRadius` units
/// after it. A field of up to `contextRadius` units fits in the window whole, so a replace of a
/// whole short field compares the whole value. The check runs on a fresh read right before the
/// write, so it covers any change since the read, by the user or by an earlier step.
public struct FieldSnapshot: Sendable, Equatable {
    public static let contextRadius = 4_000

    public let fieldLength: Int
    public let window: NSRange
    public let text: String

    /// The part of a field of `fieldLength` units that a snapshot around `range` holds.
    public static func window(around range: NSRange, fieldLength: Int) -> NSRange {
        let start = max(0, range.location - contextRadius)
        let end = min(fieldLength, NSMaxRange(range) + contextRadius)
        return NSRange(location: start, length: max(0, end - start))
    }

    /// `text` is the field's text in `window`. Nil when its length does not match the window,
    /// so a snapshot never holds a read that the app cut short.
    public init?(window: NSRange, text: String, fieldLength: Int) {
        guard window.location >= 0, NSMaxRange(window) <= fieldLength, text.utf16.count == window.length else {
            return nil
        }
        self.fieldLength = fieldLength
        self.window = window
        self.text = text
    }

    /// A snapshot around `range` cut from the whole value of the field.
    public init?(of value: String, around range: NSRange) {
        let length = value.utf16.count
        self.init(read: value, in: NSRange(location: 0, length: length), around: range, fieldLength: length)
    }

    /// The part of the field to read for a snapshot around `range`: its window and one more
    /// unit on each side the field has one, so the window can take the other half of a
    /// surrogate pair at its edge.
    public static func readRange(around range: NSRange, fieldLength: Int) -> NSRange {
        let window = window(around: range, fieldLength: fieldLength)
        let start = max(0, window.location - 1)
        return NSRange(location: start, length: min(fieldLength, NSMaxRange(window) + 1) - start)
    }

    /// A snapshot around `range` from `text`, the field's text in `read`, a range that holds
    /// `readRange(around:fieldLength:)`. Where the window's edge would split a surrogate pair,
    /// the window takes the pair's other unit, because a half pair decodes to U+FFFD and would
    /// never match the field again. Nil when the text does not fit `read`.
    public init?(read text: String, in read: NSRange, around range: NSRange, fieldLength: Int) {
        let units = Array(text.utf16)
        guard
            range.location >= 0, NSMaxRange(range) <= fieldLength, read.location >= 0, NSMaxRange(read) <= fieldLength,
            units.count == read.length
        else { return nil }
        let window = Self.window(around: range, fieldLength: fieldLength)
        var start = window.location
        var end = NSMaxRange(window)
        guard start >= read.location, end <= NSMaxRange(read) else { return nil }
        if start > read.location, start < end, UTF16.isTrailSurrogate(units[start - read.location]) { start -= 1 }
        if end < NSMaxRange(read), end > start, UTF16.isLeadSurrogate(units[end - 1 - read.location]) { end += 1 }
        let kept = String(decoding: units[(start - read.location)..<(end - read.location)], as: UTF16.self)
        self.init(window: NSRange(location: start, length: end - start), text: kept, fieldLength: fieldLength)
    }

    /// The snapshot's text in `range`, which must lie inside the window.
    public func text(in range: NSRange) -> String? {
        let units = Array(text.utf16)
        let start = range.location - window.location
        guard start >= 0, range.length >= 0, start + range.length <= units.count else { return nil }
        return String(decoding: units[start..<(start + range.length)], as: UTF16.self)
    }

    /// True when `value` has the snapshot's length and the same UTF-16 units in its window.
    public func isHeld(by value: String) -> Bool {
        let units = Array(value.utf16)
        guard units.count == fieldLength else { return false }
        return units[window.location..<NSMaxRange(window)].elementsEqual(text.utf16)
    }
}

public enum WriteVerdict: Sendable, Equatable {
    case applied
    case unchanged
    case unexpected

    private static let noBreakSpace: UTF16.CodeUnit = 0x00A0
    private static let space: UTF16.CodeUnit = 0x0020

    /// Judges a field value read after a write against the value read before it.
    /// Compares UTF-16 code units, because Swift `String ==` calls canonically equivalent
    /// text of different lengths equal, and every AX range counts UTF-16 units.
    public static func compare(before: String, after: String, write: NSRange, text: String) -> WriteVerdict {
        var expected = Array(before.utf16)
        guard write.location >= 0, write.length >= 0, NSMaxRange(write) <= expected.count else { return .unexpected }
        expected.replaceSubrange(write.location..<NSMaxRange(write), with: text.utf16)
        let found = comparable(Array(after.utf16))
        if found == comparable(expected) { return .applied }
        if found == comparable(Array(before.utf16)) { return .unchanged }
        return .unexpected
    }

    // Web text turns spaces into U+00A0. One unit maps to one unit, so every offset holds.
    private static func comparable(_ units: [UTF16.CodeUnit]) -> [UTF16.CodeUnit] {
        units.map { $0 == noBreakSpace ? space : $0 }
    }
}
