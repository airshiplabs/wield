import AppKit
import WieldCore
@preconcurrency import ScreenCaptureKit

enum Screenshotter {
    private static let longestSidePixels: CGFloat = 1568

    static func capturePNG(ofTopLeftRect rect: CGRect) async -> Data? {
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
