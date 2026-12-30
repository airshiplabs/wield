import AppKit
import WieldCore

extension MCPToolExecutor {
    var screenRecording: Bool {
        #if WIELD_TEST_HOOKS
        if Headless.isOn {
            return !FileManager.default.fileExists(atPath: directory.appendingPathComponent("no-pixels").path)
        }
        #endif
        return CGPreflightScreenCaptureAccess()
    }

    private func pixels(_ scan: WindowScan) async -> RedactedWindow? {
        #if WIELD_TEST_HOOKS
        if Headless.isOn {
            guard scan.pid == Headless.fixturePID, scan.bundleID == "com.airshiplabs.wield.fixture",
                  let root = ProcessInfo.processInfo.environment["WIELD_VERIFY_DIR"],
                  let data = try? Data(contentsOf: URL(fileURLWithPath: root).appendingPathComponent("fixture.png")),
                  let image = NSBitmapImageRep(data: data)?.cgImage else { return nil }
            return Screenshotter.maskFixture(image, bounds: scan.bounds, secureRects: scan.secureRects)
        }
        #endif
        return await Screenshotter.captureWindowPicture(for: scan, secureRects: scan.secureRects, reader: reader)
    }

    func screenshot(_ view: MCPWindow, annotated: Bool) async -> MCPResult? {
        guard let scan = await reader.mcpScan(view), let window = await pixels(scan) else { return nil }
        let marks = annotated ? view.marks : []
        let picture = await Task.detached { SetOfMarksRenderer.mcpPicture(window, controls: marks) }.value
        guard let picture, await reader.stillCurrent(scan), screenRecording else { return nil }
        if annotated, !(await reader.marksCurrent(view)) { return nil }
        let b = view.bounds
        let text = MCPProtocol.fenced(["app": view.bundle, "bounds": [b.minX, b.minY, b.width, b.height],
                                      "width": picture.pixelWidth, "height": picture.pixelHeight,
                                      "annotated": annotated])
        return MCPResult(text, png: picture.png)
    }

    func recognize(_ view: MCPWindow) async -> [OCRMerge.Token]? {
        guard let scan = await reader.mcpScan(view), let window = await pixels(scan) else { return nil }
        let tokens = await Task.detached {
            try? VisionTextReader.read(window, controls: view.marks, policy: .always)
        }.value
        guard await reader.stillCurrent(scan), screenRecording else { return nil }
        return tokens
    }
}
