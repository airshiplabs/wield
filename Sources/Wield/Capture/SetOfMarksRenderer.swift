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
        var occupied = window.masks
        for control in controls where !control.point.isSecure {
            let label = NSAttributedString(string: "[\(control.point.id)]", attributes: [
                .font: font, .foregroundColor: white,
            ])
            let line = CTLineCreateWithAttributedString(label)
            let width = ceil(CTLineGetTypographicBounds(line, nil, nil, nil)) + 8
            let x = min(size.width - width, floor(control.rect.minX * size.width))
            let y = min(size.height - 20, floor(control.rect.minY * size.height))
            let anchor = CGRect(x: x, y: y, width: width, height: 20)
            // Keep the same horizontal anchor when adjacent controls are narrower than their badges.
            let candidates = [anchor, anchor.offsetBy(dx: 0, dy: 21), anchor.offsetBy(dx: 0, dy: -21)]
            guard let badge = candidates.first(where: { box in
                size.contains(box) && !occupied.contains(where: box.intersects)
            }) else { continue }
            occupied.append(badge)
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

extension SetOfMarksRenderer {
    /// Reserve room for base64, metadata and a request ID up to 1 MiB.
    static func mcpPicture(_ window: RedactedWindow, controls: [WindowScan.Control]) -> ScreenPicture? {
        guard let picture = picture(window, controls: controls) else { return nil }
        let limit = 2 << 20
        if picture.png.count <= limit { return picture }
        guard let image = NSBitmapImageRep(data: picture.png)?.cgImage else { return nil }
        var width = image.width, height = image.height
        while max(width, height) > 1 {
            width = max(1, width / 2)
            height = max(1, height / 2)
            guard let bitmap = RedactedWindow.bitmap(width, height) else { return nil }
            bitmap.interpolationQuality = .high
            bitmap.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let scaled = bitmap.makeImage(),
                  let png = NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:]) else { return nil }
            if png.count <= limit {
                return ScreenPicture(png: png, pixelWidth: width, pixelHeight: height,
                                     topLeftRect: window.bounds, coverage: .window)
            }
        }
        return nil
    }
}
