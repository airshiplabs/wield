import AppKit
import Sparkle
import WieldCore

@MainActor
final class Updater: NSObject, SPUUpdaterDelegate {
    private let state: AppState
    private let busy: () -> Bool
    private var controller: SPUStandardUpdaterController?
    private var lastCheck: Date?
    private var tick: Timer?

    init(state: AppState, busy: @escaping () -> Bool) {
        self.state = state
        self.busy = busy
    }

    func start() {
        #if !WIELD_TEST_HOOKS
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension == "app",
              !CommandLine.arguments.contains("-TraceFile"),
              UserDefaults.standard.object(forKey: "TraceFile") == nil,
              let info = bundle.infoDictionary,
              let key = info["SUPublicEDKey"] as? String,
              Data(base64Encoded: key)?.count == 32,
              let feed = info["SUFeedURL"] as? String,
              let url = URL(string: feed), let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil,
              url.scheme == "https" || (info["WieldDevelopmentFeed"] as? Bool == true
                  && url.scheme == "http" && ["localhost", "127.0.0.1", "[::1]"].contains(host))
        else { return }

        let controller = SPUStandardUpdaterController(
            startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil
        )
        do {
            try controller.updater.start()
        } catch {
            Log.app.error("Could not start Sparkle: \(error.localizedDescription, privacy: .public)")
            return
        }
        self.controller = controller
        state.checkForUpdates = { [weak self] in self?.checkManually() }
        checkQuietly()
        tick = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkQuietly() }
        }
        #endif
    }

    func feedURLString(for updater: SPUUpdater) -> String? {
        Bundle.main.infoDictionary?["SUFeedURL"] as? String
    }

    private func checkQuietly() {
        guard let updater = controller?.updater, !updater.sessionInProgress else { return }
        let now = Date()
        if let lastCheck, (0..<86400).contains(now.timeIntervalSince(lastCheck)) { return }
        lastCheck = now
        updater.checkForUpdateInformation()
    }

    private func checkManually() {
        guard let updater = controller?.updater, updater.canCheckForUpdates else { return }
        Desktop.activateApp()
        updater.checkForUpdates()
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        state.availableVersion = AppVersion(item.displayVersionString)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        state.availableVersion = nil
    }

    func updater(
        _ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
        untilInvokingBlock install: @escaping () -> Void
    ) -> Bool {
        guard busy() else { return false }
        Task {
            while busy() {
                do { try await Task.sleep(for: .seconds(1)) }
                catch { return }
            }
            install()
        }
        return true
    }
}
