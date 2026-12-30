import AppKit

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

final class PasswordField: NSSecureTextField {
    var onSecureRead: (() -> Void)?

    override func accessibilityValue() -> String? {
        onSecureRead?()
        return super.accessibilityValue()
    }

    override func accessibilitySelectedText() -> String? {
        onSecureRead?()
        return super.accessibilitySelectedText()
    }
}

// Provide a readable AX value even in secure mode so a read would reach the verifier.
final class ChangingField: NSTextField {
    static let probe = "Wield fixture sample"
    var onSecureRead: (() -> Void)?

    override func accessibilityValue() -> String? {
        guard accessibilitySubrole() == .secureTextField else { return super.accessibilityValue() }
        onSecureRead?()
        return Self.probe
    }

    override func accessibilitySelectedText() -> String? {
        guard accessibilitySubrole() == .secureTextField else { return super.accessibilitySelectedText() }
        onSecureRead?()
        return Self.probe
    }
}

final class PaintedLabel: NSView {
    override func isAccessibilityElement() -> Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        bounds.fill()
        ("Forest Trail" as NSString).draw(at: CGPoint(x: 18, y: 12),
            withAttributes: [.font: NSFont.systemFont(ofSize: 34, weight: .medium), .foregroundColor: NSColor.black])
    }
}

/// The cell owns the AXPopUpButton role and value. Expose its closed menu
/// here so the button stays in the tree and the fixture never opens a modal menu.
final class FixtureChoiceCell: NSPopUpButtonCell {
    override func accessibilityChildren() -> [Any]? { menu.map { [$0] } }
}

final class Canvas: NSView {
    static let colour = NSColor(srgbRed: 1, green: 0, blue: 1, alpha: 1)

    override func draw(_ dirtyRect: NSRect) {
        Self.colour.setFill()
        bounds.fill()
    }

    override func isAccessibilityElement() -> Bool { false }
}

/// macOS finds no element in a window beneath the wallpaper, so answer from the window's frame.
final class HeadlessApplication: NSApplication {
    override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        let window = MainActor.assumeIsolated { windows.first { $0.isVisible && $0.frame.contains(point) } }
        return window?.accessibilityHitTest(point)
    }
}

@MainActor
final class Fixture: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static let labelText = "Quarterly revenue rose 12 percent to 4.2 million dollars."
    static let labelColour = NSColor(srgbRed: 1, green: 0.9, blue: 0, alpha: 1)
    static let buttonTitle = "Fixture Button"
    static let paragraphs = [
        "The first paragraph is about apples. Apples keep well in a cool cellar through the winter.",
        "The second paragraph is about bridges. A suspension bridge hangs its deck from cables.",
    ]

    static let levelBeneathWallpaper = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 2)

    private let mcp = ProcessInfo.processInfo.environment["WIELD_FIXTURE_MCP"] == "1"
    private let framesURL: URL
    private let headless: Bool
    private static let contentSize = CGSize(width: 640, height: 760)

    private let window = NSWindow(
        contentRect: CGRect(origin: .zero, size: Fixture.contentSize),
        styleMask: [.titled, .resizable],
        backing: .buffered,
        defer: false
    )
    private let label = NSTextField(labelWithString: Fixture.labelText)
    private let button = NSButton(title: Fixture.buttonTitle, target: nil, action: nil)
    private let scroll = NSTextView.scrollableTextView()
    private let canvas = Canvas()
    private let plain = NSTextField(string: "Ordinary field")
    private let subject = NSTextField(string: "Draft subject")
    private let choice = NSPopUpButton()
    private let details = NSButton(checkboxWithTitle: "Show details", target: nil, action: nil)
    private let password = PasswordField()
    private let changing = ChangingField(string: "Visible before switching")
    private let secureSignal = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
    private var buttonPresses = 0

    private var menuPressed = false
    private var cover: NSPanel?
    private var covered = false

    @objc private func updateCover() {
        let flag = framesURL.deletingLastPathComponent().appendingPathComponent("occlude")
        let wanted = FileManager.default.fileExists(atPath: flag.path)
        guard wanted != covered || wanted != (cover != nil) else { return }
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        if wanted && cover == nil {
            let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.animationBehavior = .none
            panel.level = .floating
            panel.backgroundColor = .gray
            panel.isOpaque = true
            panel.orderFrontRegardless()
            cover = panel
        } else if !wanted {
            cover?.orderOut(nil)
            cover = nil
        }
        // orderOut can return before the window server exposes the button.
        let center = CGPoint(x: rect.midX, y: rect.midY)
        guard NSWindow.windowNumber(at: center, belowWindowWithWindowNumber: 0) == (cover ?? window).windowNumber else { return }
        covered = wanted
        writeFrames()
    }

    @objc private func markFixture() {
        menuPressed = true
        writeFrames()
    }

    private var timesResignedActive = 0

    init(framesURL: URL, headless: Bool) {
        self.framesURL = framesURL
        self.headless = headless
    }

    private var textView: NSTextView { scroll.documentView as! NSTextView }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let content = FlippedView(frame: CGRect(origin: .zero, size: Self.contentSize))
        label.frame = CGRect(x: 64, y: 64, width: 512, height: 44)
        label.drawsBackground = true
        label.backgroundColor = Self.labelColour
        label.textColor = .black
        button.target = self
        button.action = #selector(resizeWindow)
        button.frame = CGRect(x: 64, y: 124, width: 160, height: 32)
        scroll.frame = CGRect(x: 64, y: 172, width: 512, height: 120)
        textView.font = .systemFont(ofSize: 14)
        textView.string = Self.paragraphs.joined(separator: "\n")
        canvas.frame = CGRect(x: 64, y: 308, width: 512, height: 148)
        plain.frame = CGRect(x: 64, y: 472, width: 240, height: 26)
        subject.frame = CGRect(x: 336, y: 514, width: 240, height: 26)
        subject.setAccessibilityLabel("Subject")
        content.addSubview(subject)
        choice.cell = FixtureChoiceCell(textCell: "", pullsDown: false)
        choice.frame = CGRect(x: 64, y: 664, width: 200, height: 28)
        for title in ["Blue", "Green"] {
            let item = NSMenuItem(title: title, action: #selector(choose), keyEquivalent: "")
            item.target = self
            choice.menu?.addItem(item)
        }
        choice.selectItem(at: 0)
        details.frame = CGRect(x: 336, y: 664, width: 200, height: 28)
        for control in [choice, details] {
            control.target = self
            control.action = #selector(recordChange)
            content.addSubview(control)
        }
        password.frame = CGRect(x: 336, y: 472, width: 240, height: 26)
        password.stringValue = ChangingField.probe
        changing.frame = CGRect(x: 64, y: 514, width: 240, height: 26)
        changing.setAccessibilitySubrole(.searchField)
        let painted = PaintedLabel(frame: CGRect(x: 64, y: 570, width: 420, height: 74))
        [label, button, scroll, canvas, plain, password, changing, painted].forEach(content.addSubview)

        let menu = NSMenu()
        menu.addItem(withTitle: "WieldFixture", action: nil, keyEquivalent: "").submenu = NSMenu(title: "WieldFixture")
        let tools = NSMenu(title: "Tools")
        tools.addItem(withTitle: "First Marker", action: #selector(markFixture), keyEquivalent: "").target = self
        var nested = tools
        for level in 1...(mcp ? 1 : 16) {
            let child = NSMenu(title: "Level \(level)")
            nested.addItem(withTitle: child.title, action: nil, keyEquivalent: "").submenu = child
            nested = child
        }
        nested.addItem(withTitle: "Deep Marker", action: #selector(markFixture), keyEquivalent: "").target = self
        if mcp {
            tools.addItem(withTitle: "Empty Trash", action: #selector(markFixture), keyEquivalent: "").target = self
        }
        tools.addItem(withTitle: "Fixture Marker", action: #selector(markFixture), keyEquivalent: "k").target = self
        menu.addItem(withTitle: "Tools", action: nil, keyEquivalent: "").submenu = tools
        NSApp.mainMenu = menu

        changing.onSecureRead = { [framesURL] in
            do {
                try Data().write(to: framesURL.appendingPathExtension("secure-read"))
            } catch {
                fatalError("could not record a secure read: \(error)")
            }
        }
        password.onSecureRead = changing.onSecureRead
        signal(SIGUSR1, SIG_IGN)
        secureSignal.setEventHandler { [weak self] in
            guard let self else { return }
            if self.mcp && self.changing.accessibilitySubrole() == .secureTextField {
                for control in [self.button, self.details, self.choice, self.plain, self.subject, self.scroll] as [NSView] {
                    control.isHidden = true
                }
                // Hiding the text area moves focus to the password field, which blocks window capture.
                self.window.makeFirstResponder(nil)
                self.saveFixtureImage()
                self.writeFrames()
                return
            }
            self.changing.setAccessibilitySubrole(.secureTextField)
            if self.mcp { self.button.title = self.details.title }
            self.writeFrames()
        }
        secureSignal.resume()

        window.title = "Wield Fixture"
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = content
        window.delegate = self
        let screen = NSScreen.screens[0].visibleFrame
        window.setFrameTopLeftPoint(CGPoint(x: screen.minX + 80, y: screen.maxY - 40))
        if headless {
            window.level = Self.levelBeneathWallpaper
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.orderFrontRegardless()
        } else {
            Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(updateCover),
                                 userInfo: nil, repeats: true)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        DispatchQueue.main.async {
            self.saveFixtureImage()
            self.writeFrames()
        }
    }

    private func saveFixtureImage() {
        if self.mcp && self.headless {
            // Render the fixture's own window, including its title bar, without reading the screen.
            guard let frame = self.window.contentView?.superview,
                  let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { fatalError() }
            frame.cacheDisplay(in: frame.bounds, to: bitmap)
            guard let data = bitmap.representation(using: .png, properties: [:]) else { fatalError() }
            do {
                try data.write(to: self.framesURL.deletingPathExtension().appendingPathExtension("png"), options: .atomic)
            } catch { fatalError("Could not save the fixture image: \(error)") }
        }
    }

    func windowDidResize(_ notification: Notification) {
        writeFrames()
    }

    func windowDidMove(_ notification: Notification) {
        writeFrames()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        writeFrames()
    }

    func applicationDidResignActive(_ notification: Notification) {
        timesResignedActive += 1
        writeFrames()
    }

    @objc private func choose(_ sender: NSMenuItem) {
        choice.select(sender)
        writeFrames()
    }

    @objc private func resizeWindow() {
        buttonPresses += 1
        window.setContentSize(CGSize(width: Self.contentSize.width + 20, height: Self.contentSize.height))
        writeFrames()
    }

    @objc private func recordChange() { writeFrames() }

    private func writeFrames() {
        let frames: [String: Any] = [
            "pid": Int(ProcessInfo.processInfo.processIdentifier),
            "active": NSApp.isActive,
            "occluded": covered,
            "occluder": json(topLeft(cover?.frame ?? .zero)),
            "buttonPresses": buttonPresses,
            "menuPressed": menuPressed,
            "timesResignedActive": timesResignedActive,
            "window": json(topLeft(window.frame)),
            "resized": window.frame.width > Self.contentSize.width,
            "label": element(screenFrame(of: label), text: Self.labelText),
            "button": element(screenFrame(of: button), text: Self.buttonTitle),
            "textView": element(screenFrame(of: scroll), text: Self.paragraphs.joined(separator: "\n")),
            "paragraph1": paragraph(0),
            "paragraph2": paragraph(1),
            "plain": element(screenFrame(of: plain), text: plain.stringValue),
            "password": element(screenFrame(of: password), text: ""),
            "changing": element(screenFrame(of: changing), text: changing.stringValue),
            "subject": subject.stringValue,
            "choice": choice.titleOfSelectedItem ?? "",
            "details": details.state == .on,
            "canvasOnly": button.isHidden,
            "secure": changing.accessibilitySubrole() == .secureTextField,
            "canvas": element(screenFrame(of: canvas), text: ""),
        ]
        do {
            try JSONSerialization.data(withJSONObject: frames, options: [.prettyPrinted, .sortedKeys])
                .write(to: framesURL, options: .atomic)
        } catch {
            fatalError("could not write \(framesURL.path): \(error.localizedDescription)")
        }
    }

    private func screenFrame(of view: NSView) -> CGRect {
        topLeft(window.convertToScreen(view.convert(view.bounds, to: nil)))
    }

    private func paragraph(_ index: Int) -> [String: Any] {
        let whole = (textView.string as NSString).range(of: Self.paragraphs[index])
        let firstWords = screenFrame(ofCharacters: NSRange(location: whole.location, length: 20))
        var paragraph = element(screenFrame(ofCharacters: whole), text: Self.paragraphs[index])
        paragraph["point"] = ["x": Double(firstWords.midX), "y": Double(firstWords.midY)]
        return paragraph
    }

    private func screenFrame(ofCharacters range: NSRange) -> CGRect {
        guard let layout = textView.layoutManager, let container = textView.textContainer else {
            fatalError("the fixture text view has no layout manager")
        }
        let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let origin = textView.textContainerOrigin
        let bounds = layout.boundingRect(forGlyphRange: glyphs, in: container)
            .offsetBy(dx: origin.x, dy: origin.y)
        return topLeft(window.convertToScreen(textView.convert(bounds, to: nil)))
    }

    private func topLeft(_ appKitRect: CGRect) -> CGRect {
        CGRect(
            x: appKitRect.minX,
            y: NSScreen.screens[0].frame.height - appKitRect.maxY,
            width: appKitRect.width,
            height: appKitRect.height
        )
    }

    private func element(_ frame: CGRect, text: String) -> [String: Any] {
        ["frame": json(frame), "point": ["x": Double(frame.midX), "y": Double(frame.midY)], "text": text]
    }

    private func json(_ rect: CGRect) -> [String: Any] {
        ["x": Double(rect.minX), "y": Double(rect.minY), "width": Double(rect.width), "height": Double(rect.height)]
    }
}

func printPixelSamples(ofPNGAt path: String) throws {
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    guard let image = NSBitmapImageRep(data: data) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    let inset = 4
    func sample(_ x: Int, _ y: Int) -> [Int] {
        guard let colour = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return [] }
        return [colour.redComponent, colour.greenComponent, colour.blueComponent].map { Int(($0 * 255).rounded()) }
    }
    let right = image.pixelsWide - 1 - inset
    let bottom = image.pixelsHigh - 1 - inset
    let samples: [String: Any] = [
        "width": image.pixelsWide,
        "height": image.pixelsHigh,
        "center": sample(image.pixelsWide / 2, image.pixelsHigh / 2),
        "topLeft": sample(inset, inset),
        "topRight": sample(right, inset),
        "bottomLeft": sample(inset, bottom),
        "bottomRight": sample(right, bottom),
    ]
    let json = try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys])
    print(String(decoding: json, as: UTF8.self))
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "pixel" where arguments.count == 2:
    do {
        try printPixelSamples(ofPNGAt: arguments[1])
    } catch {
        FileHandle.standardError.write(Data("error: \(arguments[1]): \(error.localizedDescription)\n".utf8))
        exit(1)
    }
case let framesPath? where arguments.count == 1 || arguments.dropFirst() == ["--headless"]:
    let headless = arguments.count == 2
    let application = headless ? HeadlessApplication.shared : NSApplication.shared
    let fixture = Fixture(framesURL: URL(fileURLWithPath: framesPath), headless: headless)
    application.setActivationPolicy(headless ? .accessory : .regular)
    application.delegate = fixture
    application.run()
default:
    FileHandle.standardError.write(Data("""
        usage: WieldFixture <frames.json> [--headless]
                                              show the fixture window and write its element frames;
                                              --headless keeps it beneath the wallpaper
               WieldFixture pixel <file.png>  print the size and sample colours of a PNG

        """.utf8))
    exit(2)
}
