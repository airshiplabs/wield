import AppKit
import WieldCore
@preconcurrency import ScreenCaptureKit

enum Screenshotter {
    private static let longestSidePixels: CGFloat = 1568

    // MCP look returns these bounds without capturing pixels from overlapping windows.
    static func validWindowBounds(_ rect: CGRect) -> Bool {
        !rect.isEmpty && !rect.isInfinite && [rect.minX, rect.minY, rect.maxX, rect.maxY].allSatisfy(\.isFinite)
    }

    static func capturePNG(ofTopLeftRect rect: CGRect) async -> Data? {
        guard validWindowBounds(rect) else { return nil }
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return nil }
        #endif
        guard CGPreflightScreenCaptureAccess() else { return nil }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false,
                onScreenWindowsOnly: true
            )
            let display = content.displays.max { first, second in
                area(first.frame.intersection(rect)) < area(second.frame.intersection(rect))
            }
            guard let display else { return nil }
            let visible = rect.intersection(display.frame)
            guard !visible.isEmpty else { return nil }

            // Wield is left out as an app, not window by window: the panel's selection outline
            // and the point-mode overlay can come on screen after this window list was read,
            // and a window-by-window filter would then capture them.
            let ownPID = ProcessInfo.processInfo.processIdentifier
            guard let wield = content.applications.first(where: { $0.processID == ownPID }) else {
                Log.app.error("screenshot failed: Wield is not in the list of apps to leave out")
                return nil
            }
            let filter = SCContentFilter(
                display: display,
                excludingApplications: [wield],
                exceptingWindows: content.windows.filter { window in
                    window.owningApplication?.processID == ownPID
                        && OwnWindows.isPointable(ownerPID: ownPID, ownPID: ownPID, layer: window.windowLayer)
                }
            )
            let pixelsPerPoint = CGFloat(filter.pointPixelScale)
            let longest = max(visible.width, visible.height) * pixelsPerPoint
            let scale = pixelsPerPoint * min(1, longestSidePixels / longest)

            let configuration = SCStreamConfiguration()
            configuration.sourceRect = visible.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
            configuration.width = max(1, Int(visible.width * scale))
            configuration.height = max(1, Int(visible.height * scale))
            configuration.showsCursor = false

            let image = try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: configuration
            )
            return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        } catch {
            Log.app.error("screenshot failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func area(_ rect: CGRect) -> CGFloat {
        rect.isNull ? 0 : rect.width * rect.height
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
        guard let image = copyPixels(window.image, topLeft: pixels, width: width, height: height) else { return nil }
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
                  let cropped = copyPixels(window.image, topLeft: source,
                                           width: max(1, Int(source.width.rounded(.up))),
                                           height: max(1, Int(source.height.rounded(.up)))) else { continue }
            context.draw(cropped, in: ScreenGeometry.flipped(dest, primaryScreenHeight: CGFloat(height)))
        }
        guard let image = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    private static func copyPixels(_ image: CGImage, topLeft pixels: CGRect, width: Int, height: Int) -> CGImage? {
        guard let source = RedactedWindow.bitmap(image.width, image.height),
              let dest = RedactedWindow.bitmap(width, height) else { return nil }
        source.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let srcData = source.data, let dstData = dest.data else { return nil }
        let src = srcData.bindMemory(to: UInt8.self, capacity: source.bytesPerRow * image.height)
        let dst = dstData.bindMemory(to: UInt8.self, capacity: dest.bytesPerRow * height)
        let originX = Int(pixels.minX.rounded(.down))
        let originY = Int(pixels.minY.rounded(.down))
        for row in 0..<height {
            let srcY = originY + row
            guard srcY >= 0, srcY < image.height else { continue }
            let srcRow = (image.height - 1 - srcY) * source.bytesPerRow
            let dstRow = (height - 1 - row) * dest.bytesPerRow
            for column in 0..<width {
                let srcX = originX + column
                guard srcX >= 0, srcX < image.width else { continue }
                let srcOffset = srcRow + srcX * 4
                let dstOffset = dstRow + column * 4
                dst[dstOffset] = src[srcOffset]
                dst[dstOffset + 1] = src[srcOffset + 1]
                dst[dstOffset + 2] = src[srcOffset + 2]
                dst[dstOffset + 3] = src[srcOffset + 3]
            }
        }
        return dest.makeImage()
    }

    #if WIELD_TEST_HOOKS
    static func maskFixture(_ source: CGImage, bounds: CGRect, secureRects: [CGRect]) -> RedactedWindow? {
        RedactedWindow(source: source, bounds: bounds, secureRects: secureRects)
    }
    #endif
}
