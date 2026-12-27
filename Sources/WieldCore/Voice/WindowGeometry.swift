import Foundation

/// AX global points, with y increasing downwards. Each history belongs to one window.
public struct WindowGeometry: Sendable {
    public static let limit = 16
    private var history: [CGRect] = []

    public init() {}

    private static func valid(_ frame: CGRect) -> Bool {
        frame.size.width > 0 && frame.size.height > 0 && !frame.isInfinite &&
            [frame.minX, frame.minY, frame.maxX, frame.maxY].allSatisfy(\.isFinite)
    }

    public static func target(_ layout: RuleRouter.Layout, visibleFrame v: CGRect, currentFrame c: CGRect) -> CGRect? {
        guard valid(v), valid(c), v.width >= 2, v.height >= 2 else { return nil }
        let horizontal = v.divided(atDistance: floor(v.width / 2), from: .minXEdge)
        let vertical = v.divided(atDistance: floor(v.height / 2), from: .minYEdge)
        switch layout {
        case .leftHalf: return horizontal.slice
        case .rightHalf: return horizontal.remainder
        case .topHalf: return vertical.slice
        case .bottomHalf: return vertical.remainder
        case .fill, .maximize: return v
        case .center:
            let width = min(c.width, v.width), height = min(c.height, v.height)
            return CGRect(x: v.minX + floor((v.width - width) / 2), y: v.minY + floor((v.height - height) / 2),
                          width: width, height: height)
        case .restore: return nil
        }
    }

    /// Allow AX point rounding on each edge, but reject size constraints that change the layout.
    public static func matches(_ actual: CGRect, target: CGRect) -> Bool {
        valid(actual) && valid(target) &&
            abs(actual.minX - target.minX) <= 1 && abs(actual.maxX - target.maxX) <= 1 &&
            abs(actual.minY - target.minY) <= 1 && abs(actual.maxY - target.maxY) <= 1
    }

    public mutating func record(_ frame: CGRect) {
        guard Self.valid(frame) else { return }
        if history.count == Self.limit { history.removeFirst() }
        history.append(frame)
    }

    /// Discard unreachable frames while looking for a visible undo target.
    public mutating func restore(on screens: [CGRect]) -> CGRect? {
        while let frame = restore() {
            if screens.contains(where: { !frame.intersection($0).isEmpty }) { return frame }
        }
        return nil
    }

    public mutating func restore() -> CGRect? { history.popLast() }
}
