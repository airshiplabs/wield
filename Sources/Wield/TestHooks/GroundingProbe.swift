#if WIELD_TEST_HOOKS
import AppKit
import CoreText
import WieldCore

enum GroundingProbe {
    private static func masked(_ picture: ScreenPicture, field: CGRect) -> Bool {
        guard let pixels = picture.pixelRect(of: field.insetBy(dx: -4, dy: -4)),
              let rep = NSBitmapImageRep(data: picture.png) else { return false }
        for y in Int(pixels.minY)..<Int(pixels.maxY) {
            for x in Int(pixels.minX)..<Int(pixels.maxX) {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                      c.alphaComponent == 1, (0.4...0.65).contains(c.redComponent),
                      abs(c.redComponent - c.greenComponent) < 0.01,
                      abs(c.greenComponent - c.blueComponent) < 0.01 else { return false }
            }
        }
        return true
    }

    /// Exercise the real renderer and Vision without reading the desktop or asking for permissions.
    static func pixels() async throws -> [String: Bool] {
        let bounds = CGRect(x: -300, y: 55, width: 400, height: 200)
        let field = CGRect(x: -280, y: 65, width: 320, height: 50)
        guard let context = RedactedWindow.bitmap(800, 400) else { return [:] }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 800, height: 400))
        for (text, y) in [("Hidden Sample", 305), ("Forest Trail", 80)] {
            let line = NSAttributedString(string: text, attributes: [
                .font: CTFontCreateWithName("Helvetica" as CFString, 54, nil),
                .foregroundColor: CGColor(gray: 0, alpha: 1),
            ])
            context.textPosition = CGPoint(x: 60, y: y)
            CTLineDraw(CTLineCreateWithAttributedString(line), context)
        }
        let mark = WindowScan.Control(point: .init(id: 1, kind: .button, label: "Example"),
                                      rect: CGRect(x: 0.5, y: 0.5, width: 0.1, height: 0.1))
        let adjacent = WindowScan.Control(point: .init(id: 2, kind: .button, label: "Adjacent"),
                                          rect: CGRect(x: 0.52, y: 0.5, width: 0.1, height: 0.1))
        guard let raw = context.makeImage(),
              let safe = Screenshotter.maskFixture(raw, bounds: bounds, secureRects: [field]),
              let picture = SetOfMarksRenderer.picture(safe, controls: [mark, adjacent]),
              let bitmap = NSBitmapImageRep(data: picture.png),
              let second = bitmap.colorAt(x: 418, y: 223)?.usingColorSpace(.deviceRGB),
              let ink = bitmap.colorAt(x: 402, y: 202)?.usingColorSpace(.deviceRGB) else { return [:] }
        let tokens = try VisionTextReader.read(safe, controls: [mark], policy: .automatic)
        let text = tokens.map(\.text).joined(separator: " ").lowercased()
        let labels = [kAXTitleAttribute: "  ", kAXDescriptionAttribute: "  Fixture  Button ",
                      kAXPlaceholderValueAttribute: "Example"]
        let fallback = ElementReader.windowLabel { labels[$0] }
        let placeholder = ElementReader.windowLabel { $0 == kAXPlaceholderValueAttribute ? "Example" : " " }
        return [
            "fallback": fallback == "Fixture Button" && placeholder == "Example",
            "masked": masked(picture, field: field),
            "badge": ink.redComponent < 0.1 && ink.alphaComponent == 1 && second.redComponent < 0.1,
            "recognized": text.contains("forest trail") && !text.contains("hidden") && !text.contains("sample"),
            "overlap": tokens.allSatisfy { !safe.normalizedMasks.contains(where: $0.rect.intersects) },
        ]
    }

    @MainActor
    static func fixture(reader: ElementReader, pid: pid_t, fieldCenter: CGPoint) async throws -> [String: Any] {
        guard !Headless.isOn, pid > 0,
              NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.airshiplabs.wield.fixture",
              let initial = await reader.captureActiveWindow(), initial.pid == pid else { return [:] }
        var result: [String: Any] = ["scan": true]
        if let grounded = try await reader.groundActiveWindow(ocr: .always), grounded.scan.pid == pid {
            let scan = grounded.scan
            let labels = scan.controls.compactMap { $0.point.label }.joined(separator: " ")
            let text = grounded.text.map(\.text).joined(separator: " ")
            let request = ChatRequest(guide: grounded.context(), messages: [.init(role: .user, text: "Guide")])
            let prompt = PromptComposer.guideTranscript(for: request, imagePath: "fixture.png")
            result["ax"] = labels.contains("Fixture Button") && !labels.contains("Forest Trail")
            result["ocr"] = text.lowercased().contains("forest trail")
            result["privacy"] = ![labels, text, prompt].contains { $0.localizedCaseInsensitiveContains("Wield fixture sample") }
            result["mask"] = scan.secureRects.count == 1 && scan.secureRects.allSatisfy {
                $0.contains(fieldCenter) && masked(grounded.picture, field: $0)
            }
        }
        let menus = ClosedMenuReader(reader: reader)
        let partial = await menus.scan(pid: pid, menuVersion: 1, budget: .zero)
        result["partial"] = partial?.complete == false
        for _ in 0..<8 {
            guard let page = await menus.scan(pid: pid, menuVersion: 1) else { break }
            if let item = page.entries.first(where: { $0.path == ["Tools", "Fixture Marker"] }) {
                result["depth"] = page.truncated && page.entries.contains { $0.path == ["Tools", "First Marker"] }
                    && !page.entries.contains { $0.command.title == "Deep Marker" }
                result["shortcut"] = item.command.shortcut == "⌘K"
                result["menu"] = await menus.pressMenuItem(path: item.path, pid: pid)
                break
            }
            if page.complete { break }
        }
        let command = "menu fixture marker"
        let scene = await VoiceDesktop(reader).scene(for: command, picture: false)
        result["voiceMenu"] = scene?.local(command) == .menu(path: ["Tools", "Fixture Marker"],
                                                            appBundleID: "com.airshiplabs.wield.fixture")
        let layout = WindowLayoutExecutor(reader: reader)
        let tiled = await layout.apply(.leftHalf, pid: pid)
        result["tile"] = tiled
        result["tileFrame"] = await reader.onQueue { layout.frameCheck }
        if tiled {
            result["restore"] = await layout.restore(pid: pid)
            result["restoreFrame"] = await reader.onQueue { layout.frameCheck }
        }
        return result
    }
}
#endif
