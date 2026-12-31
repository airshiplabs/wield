import AppKit
import ApplicationServices
import Foundation
import Testing
import WieldCore
@testable import Wield

@Suite struct PointCaptureTests {
    @Test func pointedSecureFieldKeepsTheMaskedRectInThePNG() async throws {
        let windowBounds = CGRect(x: 0, y: 0, width: 40, height: 20)
        let field = CGRect(x: 10, y: 4, width: 12, height: 8)
        let source = FakePointCapture()
        source.context = PointContext(appName: "Notes", windowTitle: "Doc", text: "visible")
        source.scan = try makeScan(bounds: windowBounds, bundleID: "com.apple.Notes", appName: "Notes",
                                   secureRects: [field])
        source.picture = try makePicture(bounds: windowBounds, fill: (255, 0, 0), secureRects: [field])

        let context = await PointCapture.element(makeTarget(frame: field), frame: field, source: source)
        let png = try #require(context.imagePNG)
        let sample = try pixel(in: png, x: 6, y: 4)
        #expect(sample.r == sample.g && sample.g == sample.b)
        #expect(sample.r > 100 && sample.r < 160)
        #expect(context.text == "visible")
    }

    @Test(arguments: [
        ("com.1password.1password", "1Password"),
        ("com.apple.Terminal", "Terminal"),
        ("com.apple.MobileSMS", "Messages"),
        ("com.apple.systempreferences", "System Settings"),
    ])
    func listedProtectedAppsAttachNoWindowDetails(bundleID: String, appName: String) async throws {
        let source = FakePointCapture()
        source.context = PointContext(appName: appName, windowTitle: "Secret", documentURL: "file:///tmp/secret",
                                      text: "hidden")
        source.scan = try makeScan(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                   bundleID: bundleID, appName: appName, secureRects: [])
        source.picture = try makePicture(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                         fill: (0, 255, 0), secureRects: [])

        let context = await PointCapture.element(makeTarget(frame: CGRect(x: 0, y: 0, width: 8, height: 8)),
                                                 frame: CGRect(x: 0, y: 0, width: 8, height: 8), source: source)
        #expect(context.imagePNG == nil)
        #expect(context.windowTitle == nil)
        #expect(context.documentURL == nil)
        #expect(context.text == nil)
    }

    @Test func regionOverAProtectedWindowSendsNothing() async throws {
        let region = CGRect(x: 0, y: 0, width: 30, height: 20)
        let source = FakePointCapture()
        source.listed = [
            ListedWindow(pid: 11, bundleID: "com.apple.Notes", appName: "Notes",
                         bounds: CGRect(x: 0, y: 0, width: 20, height: 20)),
            ListedWindow(pid: 12, bundleID: "com.apple.Terminal", appName: "Terminal",
                         bounds: CGRect(x: 10, y: 0, width: 20, height: 20)),
        ]
        source.scan = try makeScan(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                   bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = try makePicture(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                         fill: (0, 0, 255), secureRects: [])

        #expect(PointCapture.regionNotice(windows: source.listed) == PointCapture.blockedRegionNotice)
        let context = await PointCapture.region(frame: region, appName: "Notes", source: source)
        #expect(context.imagePNG == nil)
        #expect(context.text == nil)
        #expect(context.windowTitle == nil)
        #expect(context.documentURL == nil)
        #expect(source.pictureCalls == 0)
    }

    @Test func ordinaryAppStillAttachesImageAndText() async throws {
        let windowBounds = CGRect(x: 80, y: 31, width: 20, height: 16)
        let frame = CGRect(x: 82, y: 33, width: 10, height: 8)
        let source = FakePointCapture()
        source.context = PointContext(appName: "Notes", windowTitle: "Groceries", documentURL: "file:///tmp/notes",
                                      text: "milk")
        source.scan = try makeScan(bounds: windowBounds, bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = try makeSplitPicture(bounds: windowBounds,
                                              top: (255, 220, 0), bottom: (0, 0, 255))

        let context = await PointCapture.element(makeTarget(frame: frame), frame: frame, source: source)
        #expect(context.imagePNG != nil)
        #expect(context.windowTitle == "Groceries")
        #expect(context.documentURL == "file:///tmp/notes")
        #expect(context.text == "milk")
        let sample = try pixel(in: try #require(context.imagePNG), x: 1, y: 1)
        #expect(sample.r > 200 && sample.g > 180 && sample.b < 40)
    }

    @Test func retinaSizedWindowCropKeepsThePointedTopColours() async throws {
        let windowBounds = CGRect(x: 80, y: 31, width: 20, height: 16)
        let frame = CGRect(x: 82, y: 33, width: 10, height: 6)
        let source = FakePointCapture()
        source.context = PointContext(appName: "Notes", text: "milk")
        source.scan = try makeScan(bounds: windowBounds, bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = try makeSplitPicture(bounds: windowBounds, pixelScale: 2,
                                              top: (255, 220, 0), bottom: (0, 0, 255))

        let context = await PointCapture.element(makeTarget(frame: frame), frame: frame, source: source)
        let png = try #require(context.imagePNG)
        let image = try #require(NSBitmapImageRep(data: png)?.cgImage)
        #expect(image.width == 20)
        #expect(image.height == 12)
        let sample = try pixel(in: png, x: 2, y: 2)
        #expect(sample.r > 200 && sample.g > 180 && sample.b < 40)
    }

    @Test func missingMaskedPictureSendsTheQuestionWithoutAnImage() async throws {
        let source = FakePointCapture()
        source.context = PointContext(appName: "Notes", windowTitle: "Doc", text: "hello")
        source.scan = try makeScan(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                   bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = nil

        let context = await PointCapture.element(makeTarget(frame: CGRect(x: 0, y: 0, width: 8, height: 8)),
                                                 frame: CGRect(x: 0, y: 0, width: 8, height: 8), source: source)
        #expect(context.imagePNG == nil)
        #expect(context.text == "hello")
    }

    @Test func regionCompositeLeavesPixelsOutsideWindowsBlank() async throws {
        let region = CGRect(x: 184, y: 401, width: 20, height: 10)
        let window = CGRect(x: 184, y: 401, width: 10, height: 10)
        let source = FakePointCapture()
        source.listed = [
            ListedWindow(pid: 11, bundleID: "com.apple.Notes", appName: "Notes", bounds: window),
        ]
        source.scan = try makeScan(bounds: window, bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = try makeSplitPicture(bounds: window, top: (0, 0, 255), bottom: (255, 0, 0))

        let context = await PointCapture.region(frame: region, appName: "Notes", source: source)
        let png = try #require(context.imagePNG)
        let inside = try pixel(in: png, x: 2, y: 2)
        let outside = try pixel(in: png, x: 15, y: 2)
        #expect(inside.b > 200 && inside.r < 40)
        #expect(outside.r > 240 && outside.g > 240 && outside.b > 240)
    }

    @Test func unknownOwnerRegionSendsNothing() async throws {
        let region = CGRect(x: 0, y: 0, width: 30, height: 20)
        let source = FakePointCapture()
        source.unknownOwner = true
        source.listed = [
            ListedWindow(pid: 11, bundleID: "com.apple.Notes", appName: "Notes",
                         bounds: CGRect(x: 0, y: 0, width: 20, height: 20)),
        ]
        source.scan = try makeScan(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                   bundleID: "com.apple.Notes", appName: "Notes", secureRects: [])
        source.picture = try makePicture(bounds: CGRect(x: 0, y: 0, width: 20, height: 20),
                                         fill: (0, 0, 255), secureRects: [])

        #expect(PointCapture.regionNotice(windows: source.listed, unknownOwner: true) == PointCapture.blockedRegionNotice)
        let context = await PointCapture.region(frame: region, appName: "Notes", source: source)
        #expect(context.imagePNG == nil)
        #expect(context.text == nil)
        #expect(source.pictureCalls == 0)
    }

    @Test func captureOmitsWindowDetailsWhenTheAppCannotBeResolved() async {
        let reader = ElementReader()
        let target = HoverTarget(element: AXElementBox(element: AXUIElementCreateSystemWide()), pid: 9_999,
                                 topLeftFrame: CGRect(x: 0, y: 0, width: 8, height: 8),
                                 role: "AXStaticText", snippet: "sample")
        let context = await reader.capture(target)
        #expect(context.windowTitle == nil)
        #expect(context.documentURL == nil)
        #expect(context.text == nil)
    }

    @Test func captureOmitsDetailsWhenElementPIDDoesNotMatchTargetApp() async throws {
        let finder = try #require(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first)
        let dock = try #require(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first)
        #expect(finder.processIdentifier != dock.processIdentifier)
        let element = AXUIElementCreateApplication(finder.processIdentifier)
        var owner: pid_t = 0
        let pidRead = AXUIElementGetPid(element, &owner)
        if pidRead == .success {
            #expect(owner == finder.processIdentifier)
        }

        let reader = ElementReader()
        let frame = CGRect(x: 0, y: 0, width: 8, height: 8)
        let matching = HoverTarget(element: AXElementBox(element: element), pid: finder.processIdentifier,
                                   topLeftFrame: frame, role: "AXApplication", snippet: "Finder",
                                   paragraph: "visible-sample")
        let matched = await reader.capture(matching)
        if pidRead == .success, owner == finder.processIdentifier {
            #expect(matched.text == "visible-sample")
        }

        let mismatched = HoverTarget(element: AXElementBox(element: element), pid: dock.processIdentifier,
                                     topLeftFrame: frame, role: "AXApplication", snippet: "Finder",
                                     paragraph: "visible-sample")
        let context = await reader.capture(mismatched)
        #expect(context.windowTitle == nil)
        #expect(context.documentURL == nil)
        #expect(context.text == nil)
    }

    @Test func appDelegateDoesNotCallDisplayRectCapture() throws {
        let source = try String(contentsOf: repoRoot().appendingPathComponent("Sources/Wield/AppDelegate.swift"),
                                encoding: .utf8)
        #expect(!source.contains("capturePNG"))
        #expect(source.contains("PointCapture.element"))
        #expect(source.contains("PointCapture.region"))
        let screenshotter = try String(contentsOf: repoRoot().appendingPathComponent("Sources/Wield/Capture/Screenshotter.swift"),
                                       encoding: .utf8)
        #expect(!screenshotter.contains("capturePNG"))
    }
}

private final class FakePointCapture: PointCaptureSource, @unchecked Sendable {
    var context = PointContext(appName: "Notes")
    var scan: WindowScan?
    var picture: RedactedWindow?
    var listed: [ListedWindow] = []
    var unknownOwner = false
    var pictureCalls = 0

    func elementContext(_ target: HoverTarget) async -> PointContext { context }
    func scanOwningWindow(_ target: HoverTarget) async -> WindowScan? { scan }
    func windows(intersecting region: CGRect) -> [ListedWindow] {
        listed.filter { region.intersects($0.bounds) }
    }
    func regionHasUnknownOwner(intersecting region: CGRect) -> Bool { unknownOwner }
    func scan(_ window: ListedWindow) async -> WindowScan? { scan }
    func picture(for scan: WindowScan) async -> RedactedWindow? {
        pictureCalls += 1
        return picture
    }
}

private func makeTarget(frame: CGRect) -> HoverTarget {
    HoverTarget(element: AXElementBox(element: AXUIElementCreateSystemWide()), pid: 9_999,
                topLeftFrame: frame, role: "AXStaticText", snippet: "sample")
}

private func makeScan(bounds: CGRect, bundleID: String, appName: String, secureRects: [CGRect]) throws -> WindowScan {
    WindowScan(pid: 9_999, bundleID: bundleID, appName: appName, bounds: bounds, controls: [],
               truncated: false, secureRects: secureRects,
               window: AXElementBox(element: AXUIElementCreateSystemWide()), focus: nil)
}

private func makePicture(bounds: CGRect, fill: (UInt8, UInt8, UInt8), secureRects: [CGRect]) throws -> RedactedWindow {
    try makeSplitPicture(bounds: bounds, top: fill, bottom: fill, secureRects: secureRects)
}

private func makeSplitPicture(bounds: CGRect, pixelScale: Int = 1, top: (UInt8, UInt8, UInt8),
                              bottom: (UInt8, UInt8, UInt8), secureRects: [CGRect] = []) throws -> RedactedWindow {
    let width = Int(bounds.width) * pixelScale
    let height = Int(bounds.height) * pixelScale
    let context = try #require(RedactedWindow.bitmap(width, height))
    context.setFillColor(red: CGFloat(bottom.0) / 255, green: CGFloat(bottom.1) / 255,
                         blue: CGFloat(bottom.2) / 255, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
    context.setFillColor(red: CGFloat(top.0) / 255, green: CGFloat(top.1) / 255,
                         blue: CGFloat(top.2) / 255, alpha: 1)
    context.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
    let image = try #require(context.makeImage())
    return try #require(RedactedWindow(source: image, bounds: bounds, secureRects: secureRects))
}

private func pixel(in png: Data, x: Int, y: Int) throws -> (r: UInt8, g: UInt8, b: UInt8) {
    let image = try #require(NSBitmapImageRep(data: png)?.cgImage)
    let width = image.width
    let height = image.height
    #expect(x >= 0 && y >= 0 && x < width && y < height)
    let context = try #require(RedactedWindow.bitmap(width, height))
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    let data = try #require(context.data)
    let bytes = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * height)
    let offset = y * context.bytesPerRow + x * 4
    return (bytes[offset], bytes[offset + 1], bytes[offset + 2])
}

private func repoRoot() -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
}
