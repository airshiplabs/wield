import AppKit
import WieldCore

protocol PointCaptureSource {
    func elementContext(_ target: HoverTarget) async -> PointContext
    func scanOwningWindow(_ target: HoverTarget) async -> WindowScan?
    func windows(intersecting region: CGRect) -> [ListedWindow]
    func regionHasUnknownOwner(intersecting region: CGRect) -> Bool
    func scan(_ window: ListedWindow) async -> WindowScan?
    func picture(for scan: WindowScan) async -> RedactedWindow?
}

struct LivePointCapture: PointCaptureSource {
    let reader: ElementReader

    func elementContext(_ target: HoverTarget) async -> PointContext {
        await reader.capture(target)
    }

    func scanOwningWindow(_ target: HoverTarget) async -> WindowScan? {
        await reader.scanWindow(owning: target)
    }

    func windows(intersecting region: CGRect) -> [ListedWindow] {
        reader.listedWindows(intersecting: region)
    }

    func regionHasUnknownOwner(intersecting region: CGRect) -> Bool {
        reader.regionHasUnknownOwner(intersecting: region)
    }

    func scan(_ window: ListedWindow) async -> WindowScan? {
        await reader.scanWindow(pid: window.pid, bounds: window.bounds)
    }

    func picture(for scan: WindowScan) async -> RedactedWindow? {
        await Screenshotter.captureWindowPicture(for: scan, secureRects: scan.secureRects, reader: reader)
    }
}

enum PointCapture {
    static let blockedRegionNotice = "Wield cannot include this area."

    static func isSensitive(_ window: ListedWindow) -> Bool {
        SensitiveApps.contains(bundleIdentifier: window.bundleID, name: window.appName)
    }

    static func regionNotice(windows: [ListedWindow], unknownOwner: Bool = false) -> String? {
        unknownOwner || windows.contains(where: isSensitive) ? blockedRegionNotice : nil
    }

    static func element(_ target: HoverTarget, frame: CGRect, source: PointCaptureSource) async -> PointContext {
        var context = await source.elementContext(target)
        let app = NSRunningApplication(processIdentifier: target.pid)
        if SensitiveApps.contains(bundleIdentifier: app?.bundleIdentifier, name: context.appName) {
            context.windowTitle = nil
            context.documentURL = nil
            context.text = nil
            context.imagePNG = nil
            return context
        }
        guard let scan = await source.scanOwningWindow(target),
              !SensitiveApps.contains(bundleIdentifier: scan.bundleID, name: scan.appName),
              let picture = await source.picture(for: scan) else {
            context.imagePNG = nil
            return context
        }
        context.imagePNG = Screenshotter.pngCrop(picture, to: frame)
        return context
    }

    static func region(frame: CGRect, appName: String, source: PointCaptureSource) async -> PointContext {
        let windows = source.windows(intersecting: frame)
        if regionNotice(windows: windows, unknownOwner: source.regionHasUnknownOwner(intersecting: frame)) != nil {
            return PointContext(appName: appName, role: "screen region")
        }
        var pictures: [RedactedWindow] = []
        for window in windows where !isSensitive(window) {
            guard let scan = await source.scan(window),
                  let picture = await source.picture(for: scan) else { continue }
            pictures.append(picture)
        }
        return PointContext(
            appName: appName,
            role: "screen region",
            imagePNG: pictures.isEmpty ? nil : Screenshotter.pngComposite(pictures, in: frame)
        )
    }
}
