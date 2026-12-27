import AppKit
import CoreText
import WieldCore

enum SetOfMarksRenderer {
    static func picture(_ window: RedactedWindow, controls: [WindowScan.Control]) -> ScreenPicture? {
        let image = window.image
        let size = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let context = RedactedWindow.bitmap(image.width, image.height) else { return nil }
        context.draw(image, in: size)
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 14, nil)
        let white = CGColor(gray: 1, alpha: 1)
        let black = CGColor(gray: 0, alpha: 1)
        for control in controls where !control.point.isSecure {
            let label = NSAttributedString(string: "[\(control.point.id)]", attributes: [
                .font: font, .foregroundColor: white,
            ])
            let line = CTLineCreateWithAttributedString(label)
            let width = ceil(CTLineGetTypographicBounds(line, nil, nil, nil)) + 8
            let x = min(size.width - width, floor(control.rect.minX * size.width))
            let y = min(size.height - 20, floor(control.rect.minY * size.height))
            let badge = CGRect(x: x, y: y, width: width, height: 20)
            guard size.contains(badge), !window.masks.contains(where: badge.intersects) else { continue }
            let box = ScreenGeometry.flipped(badge, primaryScreenHeight: size.height)
            context.setFillColor(white)
            context.fill(box)
            context.setFillColor(black)
            context.fill(box.insetBy(dx: 1, dy: 1))
            context.textPosition = CGPoint(x: box.minX + 4, y: box.minY + 5)
            CTLineDraw(line, context)
        }
        guard let marked = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: marked).representation(using: .png, properties: [:]) else { return nil }
        return ScreenPicture(png: png, pixelWidth: image.width, pixelHeight: image.height,
                             topLeftRect: window.bounds, coverage: .window)
    }
}
