import AppKit
import WieldCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let appState = AppState()
    private let reader = ElementReader()
    private let voiceBar = VoiceBar()
    private lazy var voice = VoiceControlCoordinator(bar: voiceBar, state: appState, reader: reader)
    #if WIELD_TEST_HOOKS
    @MainActor final class TestHooks {
        let appState: AppState
        let reader: ElementReader
        let voiceBar: VoiceBar
        let chatPanel: ChatPanelController
        let pointMode: PointModeController
        let updater: Updater
        let agents = AgentsLifecycleProbe()
        let simulatedVoice = VoiceFixture()
        lazy var simulatedCoordinator = VoiceControlCoordinator(bar: voiceBar, state: appState, reader: reader,
            listener: SpeechListener { [unowned self] in self.simulatedVoice })

        init(_ app: AppDelegate) {
            appState = app.appState
            reader = app.reader
            voiceBar = app.voiceBar
            chatPanel = app.chatPanel
            pointMode = app.pointMode
            updater = app.updater
        }
    }
    private lazy var hooks = TestHooks(self)
    #endif
    private let chatPanel = ChatPanelController()
    private let activityWindow = ActivityWindowController()
    private let settingsWindow = SettingsWindowController()
    private lazy var pointMode = PointModeController(reader: reader)
    private let about = AboutWindow()
    private lazy var updater = Updater(state: appState) { [weak self] in
        self?.chatPanel.isOpen == true || self?.pointMode.isActive == true
    }
    private var updateItems: [NSMenuItem] = []
    private var statusItem: NSStatusItem?
    private var pointMenuItem: NSMenuItem?
    private var askMenuItem: NSMenuItem?
    private var hotKeyToken: HotKeyCenter.Token?
    private var askHotKeyToken: HotKeyCenter.Token?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do { try MCPBridge.start(reader: reader, activity: appState.activity) }
        catch { Log.app.error("MCP: \(String(describing: error), privacy: .public)") }
        appState.activity.reload()
        updater.start { [weak self] in self?.checkForUpdates() }
        appState.onUpdateChange = { [weak self] in
            guard let self else { return }
            for item in updateItems { item.title = appState.updateTitle }
        }
        installMainMenu()
        voice.prepareUI = { [weak self] in
            self?.pointMode.stop()
            self?.chatPanel.close()
        }
        installStatusItem()
        SystemSleepLockObserver.shared.onInterrupt = { [weak self] in self?.voiceBar.stop() }
        appState.onHotKeyChange = { [weak self] in self?.registerHotKeys() }
        registerHotKeys()
        appState.loadShellEnvironment()
        pointMode.onSelection = { [weak self] selection in self?.openPanel(for: selection) }
        #if WIELD_TEST_HOOKS
        startControlServer()
        #endif

        Log.app.notice("launched; accessibility: \(Permissions.accessibilityGranted, privacy: .public), screen recording: \(Permissions.screenRecordingGranted, privacy: .public)")
        Trace.write("launched", [
            "accessibility": Permissions.accessibilityGranted,
            "updaterStarted": updater.isStarted,
        ])
        if !Permissions.accessibilityGranted { Permissions.promptForAccessibility() }
        if !Permissions.accessibilityGranted || appState.settings.connections.isEmpty {
            showSettings()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func togglePointMode() {
        voiceBar.stop()
        guard Permissions.accessibilityGranted || Permissions.screenRecordingGranted else {
            showSettings()
            return
        }
        if pointMode.isActive {
            pointMode.stop()
            return
        }
        chatPanel.close()
        Task {
            let selected = await reader.focusedSelection()
            guard voiceBar.panel == nil, !pointMode.isActive else { return }
            pointMode.start(preselected: selected)
        }
    }

    @objc private func askWithoutPointing() {
        voiceBar.stop()
        pointMode.stop()
        let pointer = Desktop.pointer
        chatPanel.show(
            anchorAppKitFrame: CGRect(x: pointer.x, y: pointer.y, width: 1, height: 1),
            highlightsAnchor: false,
            chip: nil,
            appState: appState,
            contextTask: Task { nil },
            capture: ActivityCapture(.askWithoutPointing),
            notice: nil,
            onOpenSettings: { [weak self] in self?.showSettings() }
        )
    }

    @objc func showActivity() {
        voiceBar.stop()
        pointMode.stop()
        activityWindow.show(activity: appState.activity) { [weak self] in
            guard let self else { return }
            appState.settingsTab = "Activity"
            showSettings()
        }
    }

    @objc private func showSettings() {
        voiceBar.stop()
        pointMode.stop()
        settingsWindow.show(appState: appState)
    }

    private func openPanel(for selection: Selection) {
        let watch = Stopwatch("click-to-input")
        let reader = reader
        let frame = selection.topLeftFrame
        let capture: ActivityCapture?
        let chip: ChatChip
        let contextTask: Task<PointContext?, Never>
        var notice: String?

        switch selection.source {
        case let .element(target):
            capture = appState.activity.enabled ? ActivityCapture(.pointAsk, Task {
                await reader.activityTarget(for: target)
            }) : nil
            let app = NSRunningApplication(processIdentifier: target.pid)
            chip = ChatChip(icon: app?.icon, title: app?.localizedName ?? "App", snippet: target.snippet)
            contextTask = Task {
                let source = LivePointCapture(reader: reader)
                let context = await PointCapture.element(target, frame: frame, source: source)
                Self.dumpIfAsked(context)
                return context
            }
        case let .region(ownerPID):
            capture = appState.activity.enabled ? ActivityCapture(.pointRegion, Task {
                await reader.activityTarget(forRegion: frame)
            }) : nil
            let app = ownerPID.flatMap { NSRunningApplication(processIdentifier: $0) }
            let appName = app?.localizedName ?? "Screen"
            chip = ChatChip(icon: app?.icon, title: appName, snippet: "Selected area")
            if !Permissions.screenRecordingGranted {
                notice = "Screen Recording is off, so Wield cannot see this area. Turn it on in Settings."
            }
            if PointCapture.regionNotice(windows: reader.listedWindows(intersecting: frame),
                                         unknownOwner: reader.regionHasUnknownOwner(intersecting: frame)) != nil {
                notice = PointCapture.blockedRegionNotice
            }
            contextTask = Task {
                let source = LivePointCapture(reader: reader)
                let context = await PointCapture.region(frame: frame, appName: appName, source: source)
                Self.dumpIfAsked(context)
                return context
            }
        }

        chatPanel.show(
            anchorAppKitFrame: selection.appKitFrame,
            highlightsAnchor: true,
            chip: chip,
            appState: appState,
            contextTask: contextTask,
            capture: capture,
            notice: notice,
            onOpenSettings: { [weak self] in self?.showSettings() }
        )
        watch.stop()
    }

    private static func dumpIfAsked(_ context: PointContext) {
        Trace.write("context", [
            "app": context.appName,
            "role": context.role ?? "",
            "text": context.text ?? "",
            "imageBytes": context.imagePNG?.count ?? 0,
        ])
        guard Profile.defaults.bool(forKey: "DebugContextDump") else { return }
        Log.app.notice("""
            context app=\(context.appName, privacy: .public) \
            window=\(context.windowTitle ?? "-", privacy: .public) \
            document=\(context.documentURL ?? "-", privacy: .public) \
            role=\(context.role ?? "-", privacy: .public) \
            imageBytes=\(context.imagePNG?.count ?? 0, privacy: .public) \
            text=\(context.text ?? "-", privacy: .public)
            """)
    }

    private func registerHotKeys() {
        if let hotKeyToken { HotKeyCenter.shared.unregister(hotKeyToken) }
        if let askHotKeyToken { HotKeyCenter.shared.unregister(askHotKeyToken) }
        hotKeyToken = nil
        askHotKeyToken = nil
        do {
            hotKeyToken = try HotKeyCenter.shared.register(appState.hotKey) { [weak self] in
                self?.togglePointMode()
            }
            appState.hotKeyError = nil
        } catch {
            appState.hotKeyError = error.localizedDescription
            Log.app.error("\(error.localizedDescription, privacy: .public)")
            showSettings()
        }
        do {
            askHotKeyToken = try HotKeyCenter.shared.register(appState.askHotKey) { [weak self] in
                self?.askWithoutPointing()
            }
            appState.askHotKeyError = nil
        } catch {
            appState.askHotKeyError = error.localizedDescription
            Log.app.error("\(error.localizedDescription, privacy: .public)")
            showSettings()
        }
        voice.register()
        pointMenuItem?.title = "Point at Something  \(appState.hotKey.display)"
        askMenuItem?.title = "Ask Without Pointing  \(appState.askHotKey.display)"
    }

    @objc private func showAbout() {
        pointMode.stop()
        about.show(appState: appState)
    }

    @objc private func checkForUpdates() {
        pointMode.stop()
        updater.checkManually()
    }

    private func addUpdateItems(to menu: NSMenu) {
        menu.addItem(withTitle: "About Wield", action: #selector(showAbout), keyEquivalent: "").target = self
        let item = menu.addItem(withTitle: appState.updateTitle, action: #selector(checkForUpdates), keyEquivalent: "")
        item.target = self
        updateItems.append(item)
        menu.addItem(.separator())
    }

    private func installStatusItem() {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return }
        #endif
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "cursorarrow.rays",
            accessibilityDescription: "Wield"
        )
        let menu = NSMenu()
        let point = menu.addItem(withTitle: "Point at Something", action: #selector(togglePointMode), keyEquivalent: "")
        point.target = self
        pointMenuItem = point
        let ask = menu.addItem(withTitle: "Ask Without Pointing", action: #selector(askWithoutPointing), keyEquivalent: "")
        ask.target = self
        askMenuItem = ask
        voice.install(in: menu, item: item)
        menu.addItem(withTitle: "Activity…", action: #selector(showActivity), keyEquivalent: "").target = self
        menu.addItem(.separator())
        addUpdateItems(to: menu)
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Wield",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        item.menu = menu
        statusItem = item
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        addUpdateItems(to: appMenu)
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Wield", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)

        NSApp.mainMenu = mainMenu
    }
}

extension AppDelegate: NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action != #selector(checkForUpdates) || appState.canCheckForUpdates
    }
}

#if WIELD_TEST_HOOKS
extension AppDelegate {
    private func startControlServer() {
        guard let directory = Profile.verifyDirectory else { return }
        do {
            try ControlServer.start(socketPath: directory.appendingPathComponent("control.sock").path) {
                [weak self] request in
                await self?.hooks.controlReply(to: request) ?? Data()
            }
        } catch {
            fatalError("control server did not start: \(error.localizedDescription)")
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard Profile.verifyDirectory != nil else { return .terminateNow }
        Log.app.notice("ignored a quit request; scripts/verify/session.py down stops this app")
        return .terminateCancel
    }
}
#endif
