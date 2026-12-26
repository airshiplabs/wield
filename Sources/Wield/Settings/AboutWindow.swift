import SwiftUI

struct UpdateButton: View {
    let appState: AppState

    var body: some View {
        Button(appState.updateTitle) { appState.checkForUpdates?() }
            .disabled(appState.checkForUpdates == nil)
            .help(appState.checkForUpdates == nil ? "Updates are unavailable in this build." : appState.updateTitle)
    }
}

@MainActor
final class AboutWindow {
    private var window: NSWindow?

    func show(appState: AppState) {
        if window == nil {
            let view = VStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80)
                Text("Wield").font(.title.bold())
                Text("Version \(appState.version)").foregroundStyle(.secondary)
                UpdateButton(appState: appState).padding(.top, 6)
            }
            .padding(28)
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
