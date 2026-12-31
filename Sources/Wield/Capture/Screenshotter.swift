import AppKit
import WieldCore
@preconcurrency import ScreenCaptureKit

enum Screenshotter {
    private static let longestSidePixels: CGFloat = 1568

    // MCP look returns these bounds without capturing pixels from overlapping windows.
    static func validWindowBounds(_ rect: CGRect) -> Bool {
        !rect.isEmpty && !rect.isInfinite && [rect.minX, rect.minY, rect.maxX, rect.maxY].allSatisfy(\.isFinite)
    }
}

/// Only the masking pass can construct the input to Vision and the badge renderer.
struct RedactedWindow: Sendable {
    let image: CGImage
    let bounds: CGRect
    let masks: [CGRect] // top-left pixels

    init?(source: CGImage, bounds: CGRect, secureRects: [CGRect]) {
        let width = source.width, height = source.height
        guard let context = Self.bitmap(width, height) else { return nil }
        let mapping = ScreenPicture(png: Data(), pixelWidth: width, pixelHeight: height,
                                    topLeftRect: bounds, coverage: .window)
        var masks: [CGRect] = []
        context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.setBlendMode(.copy)
        context.setShouldAntialias(false)
        context.setFillColor(gray: 0.5, alpha: 1)
        for rect in secureRects {
            guard let pixels = mapping.pixelRect(of: rect.insetBy(dx: -4, dy: -4)) else { return nil }
            context.fill(ScreenGeometry.flipped(pixels, primaryScreenHeight: CGFloat(height)))
            masks.append(pixels)
        }
        guard let result = context.makeImage() else { return nil }
        image = result
        self.masks = masks
        self.bounds = bounds
    }

    static func bitmap(_ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    var normalizedMasks: [CGRect] {
        masks.map { $0.applying(CGAffineTransform(scaleX: 1 / CGFloat(image.width), y: 1 / CGFloat(image.height))) }
    }
}

extension Screenshotter {
    static func captureWindowPicture(for scan: WindowScan, secureRects: [CGRect], reader: ElementReader) async -> RedactedWindow? {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return nil }
        #endif
        guard !SensitiveApps.contains(bundleIdentifier: scan.bundleID, name: scan.appName),
              secureRects == scan.secureRects, await reader.stillCurrent(scan), CGPreflightScreenCaptureAccess(),
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true) else { return nil }
        let matches = content.windows.filter {
            $0.windowLayer == 0 && $0.frame == scan.bounds && $0.owningApplication?.processID == scan.pid &&
                $0.owningApplication?.bundleIdentifier == scan.bundleID
        }
        // Single-window capture excludes overlays and other applications, even when they occlude the target.
        guard matches.count == 1, let window = matches.first else { return nil }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        config.ignoreShadowsSingleWindow = true
        if #available(macOS 14.2, *) { config.includeChildWindows = false }
        config.showsCursor = false
        let scale = min(CGFloat(filter.pointPixelScale), longestSidePixels / max(scan.bounds.width, scan.bounds.height))
        config.width = max(1, Int(scan.bounds.width * scale))
        config.height = max(1, Int(scan.bounds.height * scale))
        guard await reader.stillCurrent(scan),
              let raw = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config),
              raw.width == config.width, raw.height == config.height, await reader.stillCurrent(scan) else { return nil }
        return RedactedWindow(source: raw, bounds: scan.bounds, secureRects: secureRects)
    }

    static func pngCrop(_ window: RedactedWindow, to rect: CGRect) -> Data? {
        let visible = rect.intersection(window.bounds)
        guard Screenshotter.validWindowBounds(visible) else { return nil }
        let mapping = ScreenPicture(png: Data(), pixelWidth: window.image.width, pixelHeight: window.image.height,
                                    topLeftRect: window.bounds, coverage: .window)
        guard let pixels = mapping.pixelRect(of: visible) else { return nil }
        let width = max(1, Int(pixels.width.rounded(.up)))
        let height = max(1, Int(pixels.height.rounded(.up)))
        guard let image = drawCrop(window.image, topLeft: pixels, width: width, height: height) else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    /// Paint masked windows into `region`. Pixels outside those windows stay blank.
    static func pngComposite(_ windows: [RedactedWindow], in region: CGRect) -> Data? {
        guard validWindowBounds(region) else { return nil }
        let longest = max(region.width, region.height)
        let scale = min(1, longestSidePixels / longest)
        let width = max(1, Int((region.width * scale).rounded(.up)))
        let height = max(1, Int((region.height * scale).rounded(.up)))
        guard let context = RedactedWindow.bitmap(width, height) else { return nil }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let mapping = ScreenPicture(png: Data(), pixelWidth: width, pixelHeight: height,
                                    topLeftRect: region, coverage: .pointedArea)
        for window in windows.reversed() {
            let visible = window.bounds.intersection(region)
            guard let dest = mapping.pixelRect(of: visible) else { continue }
            let sourceMap = ScreenPicture(png: Data(), pixelWidth: window.image.width, pixelHeight: window.image.height,
                                          topLeftRect: window.bounds, coverage: .window)
            guard let source = sourceMap.pixelRect(of: visible),
                  let cropped = drawCrop(window.image, topLeft: source,
                                         width: max(1, Int(source.width.rounded(.up))),
                                         height: max(1, Int(source.height.rounded(.up)))) else { continue }
            context.draw(cropped, in: ScreenGeometry.flipped(dest, primaryScreenHeight: CGFloat(height)))
        }
        guard let image = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    /// Draw the top-left pixel rect of `image` into a new bitmap. CGContext origin is bottom-left.
    private static func drawCrop(_ image: CGImage, topLeft pixels: CGRect, width: Int, height: Int) -> CGImage? {
        guard let context = RedactedWindow.bitmap(width, height) else { return nil }
        let drawRect = CGRect(
            x: -pixels.minX,
            y: pixels.maxY - CGFloat(image.height),
            width: CGFloat(image.width),
            height: CGFloat(image.height)
        )
        context.draw(image, in: drawRect)
        return context.makeImage()
    }

    #if WIELD_TEST_HOOKS
    static func maskFixture(_ source: CGImage, bounds: CGRect, secureRects: [CGRect]) -> RedactedWindow? {
        RedactedWindow(source: source, bounds: bounds, secureRects: secureRects)
    }
    #endif
}
