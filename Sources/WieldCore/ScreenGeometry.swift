import CoreGraphics

public enum ScreenGeometry {
    public static func flipped(_ point: CGPoint, primaryScreenHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    public static func wrapsAround(_ textFrame: CGRect, siblings: [CGRect]) -> Bool {
        siblings.contains { sibling in
            textFrame.contains(CGPoint(x: sibling.midX, y: sibling.midY))
                && textFrame.height >= sibling.height * 1.5
        }
    }

    public static func flipped(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}

extension ScreenGeometry {
    /// Capture bounds are global points. Backing scale only affects drawing.
    public static func annotation(_ rect: CGRect, capture: CGRect, primaryHeight: CGFloat) -> CGRect {
        flipped(CGRect(x: capture.minX + rect.minX * capture.width, y: capture.minY + rect.minY * capture.height,
                       width: rect.width * capture.width, height: rect.height * capture.height),
                primaryScreenHeight: primaryHeight)
    }

    public static func labelFrame(size: CGSize, target: CGRect, visible: CGRect, obstacles: [CGRect]) -> CGRect? {
        let x = target.midX - size.width / 2, y = target.midY - size.height / 2
        let origins = [CGPoint(x: x, y: target.maxY + 8), CGPoint(x: x, y: target.minY - size.height - 8),
                       CGPoint(x: target.maxX + 8, y: y), CGPoint(x: target.minX - size.width - 8, y: y)]
        return origins.map { CGRect(origin: $0, size: size) }.first { frame in
            visible.contains(frame) && !obstacles.contains(where: frame.intersects)
        }
    }
}
