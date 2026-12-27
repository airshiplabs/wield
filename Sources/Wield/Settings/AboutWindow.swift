import SwiftUI

struct UpdateButton: View {
    let appState: AppState

    var body: some View {
        Button(appState.updateTitle) { appState.checkForUpdates?() }
            .disabled(!appState.canCheckForUpdates)
            .help(appState.checkForUpdates == nil ? "Updates are unavailable in this build." : appState.updateTitle)
    }
}

@MainActor
final class AboutWindow {
    private var window: NSWindow?
    #if WIELD_TEST_HOOKS
    private var buttonFrame = CGRect.zero
    #endif

    func show(appState: AppState) {
        if window == nil {
            let view = VStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80)
                Text("Wield").font(.title.bold()).lineLimit(1).fixedSize()
                Text("Version \(appState.version)").foregroundStyle(.secondary).lineLimit(1).fixedSize()
                UpdateButton(appState: appState)
                    .fixedSize()
                    #if WIELD_TEST_HOOKS
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("About content")) } action: { [weak self] in
                        self?.buttonFrame = $0
                    }
                    #endif
                    .padding(.top, 6)
            }
            .padding(28)
            .frame(minWidth: 320)
            .fixedSize()
            #if WIELD_TEST_HOOKS
            .coordinateSpace(name: "About content")
            #endif
            let created = NSWindow(contentViewController: NSHostingController(rootView: view))
            created.title = "About Wield"
            created.styleMask = [.titled, .closable]
            created.isReleasedWhenClosed = false
            created.center()
            window = created
        }
        guard let window else { return }
        Desktop.activateApp()
        Desktop.show(window)
        Desktop.giveKeys(to: window)
    }
}

#if WIELD_TEST_HOOKS
import WieldCore

extension AboutWindow {
    func probe() async throws -> [String: Bool] {
        guard Headless.isOn, let directory = Profile.verifyDirectory else { throw ControlError("Headless only") }
        let state = AppState()
        state.canCheckForUpdates = true
        var results: [String: Bool] = [:]
        show(appState: state)
        guard let window, let content = window.contentView, let frame = content.superview else {
            throw ControlError("Missing About window")
        }
        defer { window.close() }
        for (mode, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            window.appearance = NSAppearance(named: appearance)
            for (name, version) in [("check", nil), ("available", AppVersion("0.2.0"))] {
                state.availableVersion = version
                let key = "about-\(mode)-\(name)"
                let title = version == nil ? "Check for Updates…" : "Update Available (v0.2.0)…"
                let ideal = NSHostingView(rootView: UpdateButton(appState: state).fixedSize()).fittingSize
                let deadline = ContinuousClock.now + .seconds(1)
                repeat {
                    try await Task.sleep(for: .milliseconds(20))
                    frame.layoutSubtreeIfNeeded()
                    window.displayIfNeeded()
                } while abs(buttonFrame.width - ideal.width) > 1 && ContinuousClock.now < deadline
                let bounds = content.bounds
                results[key + "-safe"] = window.isVisible && window.level == Headless.level && window.ignoresMouseEvents
                    && !window.isKeyWindow && !NSApp.isActive && Headless.windowsInView.isEmpty
                results[key + "-width"] = bounds.width == 320 && !window.styleMask.contains(.resizable)
                results[key + "-title"] = window.title == "About Wield" && window.titleVisibility == .visible
                    && window.styleMask.contains([.titled, .closable])
                    && window.frame.width >= NSWindow.minFrameWidth(withTitle: window.title, styleMask: window.styleMask)
                results[key + "-button"] = state.updateTitle == title && ideal.width > 0
                    && abs(buttonFrame.width - ideal.width) <= 1 && buttonFrame.height >= ideal.height - 1
                    && bounds.insetBy(dx: 27, dy: 27).contains(buttonFrame)
                // Draw the window's own view hierarchy. Never sample the desktop.
                guard let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else {
                    throw ControlError("No About bitmap")
                }
                frame.cacheDisplay(in: frame.bounds, to: bitmap)
                guard let data = bitmap.representation(using: .png, properties: [:]) else {
                    throw ControlError("No About PNG")
                }
                try data.write(to: directory.appendingPathComponent(key + ".png"))
            }
        }
        return results
    }
}
#endif
