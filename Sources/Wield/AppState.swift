import AppKit
import Observation
import WieldCore

struct MissingConnectionError: LocalizedError {
    let errorDescription: String?
}

@MainActor
@Observable
final class AppState {
    private static let hotKeyDefaultsKey = "HotKey"
    private static let askHotKeyDefaultsKey = "AskHotKey"
    private static let inputModeDefaultsKey = "DefaultInputMode"

    let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
        .flatMap(AppVersion.init)?.description ?? "Unknown"
    var canCheckForUpdates = false
    var checkForUpdates: (() -> Void)?
    var availableVersion: AppVersion? {
        didSet { onUpdateChange?() }
    }
    var updateTitle: String {
        availableVersion.map { "Update Available (v\($0))…" } ?? "Check for Updates…"
    }
    @ObservationIgnored var onUpdateChange: (() -> Void)?

    var settings: ConnectionSettings {
        didSet { saveSettings() }
    }

    var hotKey: KeyCombo {
        didSet {
            Profile.defaults.set(try? JSONEncoder().encode(hotKey), forKey: Self.hotKeyDefaultsKey)
            onHotKeyChange?()
        }
    }

    var askHotKey: KeyCombo {
        didSet {
            Profile.defaults.set(try? JSONEncoder().encode(askHotKey), forKey: Self.askHotKeyDefaultsKey)
            onHotKeyChange?()
        }
    }

    var defaultInputMode: InputMode {
        didSet { Profile.defaults.set(defaultInputMode.rawValue, forKey: Self.inputModeDefaultsKey) }
    }

    var settingsTab = "General"
    let activity: ActivityController
    let voice: VoicePreferences

    func setVoiceShortcut(_ shortcut: KeyCombo?) {
        voice.record(shortcut, excluding: [hotKey, askHotKey])
    }

    var hotKeyError: String?
    var askHotKeyError: String?
    var reportedModels: [UUID: String] = [:]
    var shellEnvironment = ProcessInfo.processInfo.environment

    @ObservationIgnored var onHotKeyChange: (() -> Void)?
    @ObservationIgnored private let store: ConnectionStore

    init(voice: VoicePreferences = VoicePreferences(), activity: ActivityController = ActivityController()) {
        self.activity = activity
        self.voice = voice
        store = ConnectionStore(fileURL: Profile.directory.appendingPathComponent("connections.json"))
        do {
            settings = try store.load()
        } catch {
            Log.app.error("could not read connections: \(error.localizedDescription, privacy: .public)")
            settings = ConnectionSettings()
        }
        hotKey = Profile.defaults.data(forKey: Self.hotKeyDefaultsKey)
            .flatMap { try? JSONDecoder().decode(KeyCombo.self, from: $0) } ?? .standard
        askHotKey = Profile.defaults.data(forKey: Self.askHotKeyDefaultsKey)
            .flatMap { try? JSONDecoder().decode(KeyCombo.self, from: $0) } ?? .standardAsk
        defaultInputMode = Profile.defaults.string(forKey: Self.inputModeDefaultsKey)
            .flatMap(InputMode.init(rawValue:)) ?? .typing
    }

    func loadShellEnvironment() {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        Task.detached(priority: .utility) {
            guard let environment = ShellEnvironment.capture(shell: shell) else {
                Log.app.error("could not read the login shell environment; commands use the app's own")
                return
            }
            await MainActor.run { self.shellEnvironment = environment }
        }
    }

    func add(_ preset: ConnectionPreset) {
        let config = preset.makeConfig()
        settings.connections.append(config)
        settings.selectedID = config.id
    }

    func remove(_ id: UUID) {
        Keychain.write("", account: id.uuidString)
        settings.connections.removeAll { $0.id == id }
        if settings.selectedID == id { settings.selectedID = settings.connections.first?.id }
    }

    func makeSelectedConnection() throws -> any Connection {
        guard let config = settings.selected else {
            throw MissingConnectionError(errorDescription: "No connection yet. Add one in Settings.")
        }
        switch config.kind {
        case let .api(baseURL, model, acceptsImages):
            guard let url = URL(string: baseURL), url.scheme?.hasPrefix("http") == true else {
                throw ConnectionError.invalidBaseURL(baseURL)
            }
            return OpenAICompatibleConnection(
                baseURL: url,
                model: model,
                apiKey: Keychain.read(account: config.id.uuidString),
                acceptsImages: acceptsImages
            )
        case let .command(command, format):
            guard !command.trimmingCharacters(in: .whitespaces).isEmpty else {
                throw MissingConnectionError(errorDescription: "\"\(config.name)\" has no command. Set one in Settings.")
            }
            return CommandConnection(
                command: command,
                format: format,
                environment: shellEnvironment,
                workingDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("Wield")
            )
        }
    }

    private func saveSettings() {
        do {
            try store.save(settings)
        } catch {
            Log.app.error("could not save connections: \(error.localizedDescription, privacy: .public)")
        }
    }
}

@MainActor
@Observable
final class VoicePreferences {
    private let defaults: UserDefaults
    var activation: VoiceActivationMode {
        didSet {
            defaults.set(activation.rawValue, forKey: "VoiceActivation")
            onShortcutChange?()
        }
    }
    var mode: VoiceControlMode {
        didSet { defaults.set(mode == .act, forKey: "VoiceActPreview") }
    }
    var spoken: Bool {
        didSet {
            defaults.set(spoken, forKey: "VoiceSpoken")
            if !spoken { VoiceSpeaker.shared.stop() }
        }
    }
    var voiceID: String {
        didSet { defaults.set(voiceID, forKey: "VoiceID") }
    }
    private(set) var shortcut: KeyCombo?
    @ObservationIgnored var onShortcutChange: (() -> Void)?
    var error: String?

    init(defaults: UserDefaults = Profile.defaults) {
        self.defaults = defaults
        activation = defaults.string(forKey: "VoiceActivation") == VoiceActivationMode.toggle.rawValue ? .toggle : .holdToTalk
        mode = defaults.bool(forKey: "VoiceActPreview") ? .act : .guide
        spoken = defaults.bool(forKey: "VoiceSpoken")
        voiceID = defaults.string(forKey: "VoiceID") ?? ""
        shortcut = defaults.data(forKey: "VoiceShortcut").flatMap { try? JSONDecoder().decode(KeyCombo.self, from: $0) }
    }

    func conflicts(_ other: KeyCombo) -> Bool {
        shortcut?.keyCode == other.keyCode && shortcut?.carbonModifiers == other.carbonModifiers
    }

    func record(_ candidate: KeyCombo?, excluding reserved: [KeyCombo],
                validate: (KeyCombo) throws -> Void = { combo in
                    let token = try HotKeyCenter.shared.register(combo) {}
                    HotKeyCenter.shared.unregister(token)
                }) {
        error = nil
        if let candidate {
            guard candidate.keyCode != KeyCombo.escape.keyCode, candidate.carbonModifiers != 0,
                  !reserved.contains(where: {
                      $0.keyCode == candidate.keyCode && $0.carbonModifiers == candidate.carbonModifiers
                  }) else {
                error = "Choose a shortcut other than Esc, Point or Ask."
                return
            }
            if conflicts(candidate) { return }
            do { try validate(candidate) }
            catch { self.error = error.localizedDescription; return }
        }
        shortcut = candidate
        onShortcutChange?()
        defaults.set(candidate.flatMap { try? JSONEncoder().encode($0) }, forKey: "VoiceShortcut")
    }
}
