import CoreGraphics
import Foundation

/// Visual hints in the original capture's unit square, measured from its top left.
public struct AnnotationPlan: Sendable, Equatable {
    public enum Annotation: Sendable, Equatable {
        case highlight(CGRect)
        case callout(CGPoint, String)
        case arrow(from: CGPoint, to: CGPoint)
        case badge(CGPoint, String)
    }

    public static let maxCount = 12
    public static let maxTTL: TimeInterval = 30
    public static let labelLimit = 80
    public let ttl: TimeInterval
    public let annotations: [Annotation]

    /// A single JSON directive, e.g. {"ttl":5,"annotations":[{"kind":"highlight","rect":[0,0,1,1]}]}.
    /// Reject the whole list on error so a badge never refers to the wrong target.
    public static func parse(_ directive: String) -> AnnotationPlan? {
        guard directive.utf8.count <= 65_536,
              let object = try? JSONSerialization.jsonObject(with: Data(directive.utf8)) as? [String: Any],
              object.count == 2, let ttl = number(object["ttl"]), ttl > 0,
              let items = object["annotations"] as? [[String: Any]], (1...maxCount).contains(items.count),
              strictSyntax(directive, keys: object.count + items.reduce(0) { $0 + $1.count })
        else { return nil }

        var annotations: [Annotation] = []
        for item in items {
            guard let annotation = annotation(item) else { return nil }
            annotations.append(annotation)
        }
        return AnnotationPlan(ttl: min(maxTTL, max(1, ttl)), annotations: annotations)
    }

    // Foundation accepts trailing commas and collapses duplicate keys. Count key separators
    // outside quoted strings and compare with the number of keys in this two-level schema.
    private static func strictSyntax(_ json: String, keys: Int) -> Bool {
        var quoted = false
        var escaped = false
        var comma = false
        var count = 0
        for scalar in json.unicodeScalars {
            if quoted {
                if escaped { escaped = false }
                else if scalar == "\\" { escaped = true }
                else if scalar == "\"" { quoted = false }
            } else if !scalar.properties.isWhitespace {
                if comma && (scalar == "}" || scalar == "]") { return false }
                if scalar == ":" { count += 1 }
                quoted = scalar == "\""
                comma = scalar == ","
            }
        }
        return count == keys
    }

    private static func number(_ value: Any?) -> Double? {
        guard let value = value as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(),
              value.doubleValue.isFinite else { return nil }
        return value.doubleValue
    }

    private static func unit(_ n: Double) -> Double { min(1, max(0, n)) }

    private static func point(_ value: Any?) -> CGPoint? {
        guard let values = value as? [Any], values.count == 2,
              let x = number(values[0]), let y = number(values[1]) else { return nil }
        return CGPoint(x: unit(x), y: unit(y))
    }

    private static func annotation(_ item: [String: Any]) -> Annotation? {
        switch item["kind"] as? String {
        case "highlight":
            guard item.count == 2, let rect = item["rect"] as? [Any], rect.count == 4,
                  let x = number(rect[0]), let y = number(rect[1]),
                  let width = number(rect[2]), let height = number(rect[3]),
                  width > 0, height > 0 else { return nil }
            let left = unit(x), top = unit(y), right = unit(x + width), bottom = unit(y + height)
            guard left < right, top < bottom else { return nil }
            return .highlight(CGRect(x: left, y: top, width: right - left, height: bottom - top))
        case "arrow":
            guard item.count == 3, let from = point(item["from"]), let to = point(item["to"]), from != to else { return nil }
            return .arrow(from: from, to: to)
        case "callout", "badge":
            guard item.count == 3, let anchor = point(item["point"]), let raw = item["label"] as? String else { return nil }
            // Bound combining sequences before counting user-perceived characters.
            let clean = raw.unicodeScalars.prefix(labelLimit * 4).filter {
                $0.properties.isWhitespace || ($0.properties.generalCategory != .format && $0.properties.generalCategory != .control)
            }
            let label = TextFlattening.snippet(String(clean), limit: labelLimit)
            guard !label.isEmpty else { return nil }
            return item["kind"] as? String == "badge" ? .badge(anchor, label) : .callout(anchor, label)
        default: return nil
        }
    }
}
