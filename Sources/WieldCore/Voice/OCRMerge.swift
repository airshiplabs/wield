import Foundation

public enum OCRMerge {
    public struct Token: Equatable, Sendable {
        public let text: String
        public let rect: CGRect
        public init(text: String, rect: CGRect) {
            self.text = text
            self.rect = rect
        }
    }

    /// Vision inputs use a bottom-left origin. Masks and results use top-left, all normalized.
    public static func merge(_ tokens: [Token], axLabels: [String], secureRects: [CGRect]) -> [Token] {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        func valid(_ r: CGRect) -> Bool {
            r.size.width > 0 && r.size.height > 0 && unit.contains(r)
        }
        guard secureRects.allSatisfy(valid) else { return [] }
        var seen = Set(axLabels.map { TextFlattening.snippet($0, limit: PointControl.labelLimit).lowercased() })
        var result: [Token] = []
        for token in tokens {
            guard valid(token.rect) else { continue }
            let rect = ScreenGeometry.flipped(token.rect, primaryScreenHeight: 1)
            guard !secureRects.contains(where: rect.intersects) else { continue }
            let text = TextFlattening.snippet(token.text, limit: PointControl.labelLimit)
            guard !text.isEmpty, seen.insert(text.lowercased()).inserted else { continue }
            result.append(Token(text: text, rect: rect))
        }
        return result
    }
}
