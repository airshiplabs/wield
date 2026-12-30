import AppKit
import Carbon.HIToolbox
import SwiftUI
import AVFoundation
import WieldCore

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?

    func show(appState: AppState) {
        if window == nil {
            let created = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 540, height: 620),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            created.title = "Wield Settings"
            created.isReleasedWhenClosed = false
            created.contentView = NSHostingView(rootView: SettingsView(appState: appState))
            created.center()
            window = created
        }
        guard let window else { return }
        Desktop.activateApp()
        Desktop.show(window)
        Desktop.giveKeys(to: window)
    }
}

struct SettingsView: View {
    @Bindable var appState: AppState
    @State var agents = AgentsModel.current()

    var body: some View {
        TabView(selection: $appState.settingsTab) {
            general.tag("General").tabItem { Text("General") }
            VoiceSettings(appState: appState).tag("Voice").tabItem { Text("Voice") }
            Group {
                if let agents { AgentsSettingsView(model: agents) }
                else { Text("Agent settings unavailable.") }
            }.tag("Agents").tabItem { Text("Agents") }
            ActivitySettingsView(activity: appState.activity)
                .tag("Activity").tabItem { Text("Activity") }
        }
        .frame(width: 540, height: 620)
    }

    private var general: some View {
        Form {
            Section("Wield") {
                HStack {
                    Text("Version \(appState.version)")
                    Spacer()
                    UpdateButton(appState: appState)
                }
            }

            Section("Permissions") {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    PermissionRow(
                        title: "Accessibility",
                        detail: "Lets Wield find and read the element under your pointer.",
                        granted: Permissions.accessibilityGranted,
                        grant: {
                            Permissions.promptForAccessibility()
                            Permissions.openAccessibilitySettings()
                        }
                    )
                    PermissionRow(
                        title: "Screen Recording",
                        detail: "Lets Wield send a picture of what you pointed at. Relaunch Wield after turning it on.",
                        granted: Permissions.screenRecordingGranted,
                        grant: {
                            Task {
                                await Permissions.promptForScreenRecording()
                                Permissions.openScreenRecordingSettings()
                            }
                        }
                    )
                }
            }

            Section("Shortcut") {
                HotKeyRecorder(title: "Point mode", combo: appState.hotKey) { new in
                    if appState.voice.conflicts(new) { appState.hotKeyError = "Voice already uses this shortcut." }
                    else { appState.hotKey = new }
                }
                if let hotKeyError = appState.hotKeyError {
                    Text(hotKeyError).font(.caption).foregroundStyle(.red)
                }
                HotKeyRecorder(title: "Ask without pointing", combo: appState.askHotKey) { new in
                    if appState.voice.conflicts(new) { appState.askHotKeyError = "Voice already uses this shortcut." }
                    else { appState.askHotKey = new }
                }
                if let askHotKeyError = appState.askHotKeyError {
                    Text(askHotKeyError).font(.caption).foregroundStyle(.red)
                }
            }

            Section("Input") {
                Picker("Start the chat with", selection: $appState.defaultInputMode) {
                    ForEach(InputMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("Connections") {
                if appState.settings.connections.isEmpty {
                    Text("No connections yet.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Answer with", selection: selectedID) {
                        ForEach(appState.settings.connections) { connection in
                            Text(connection.name).tag(connection.id)
                        }
                    }
                }
                ForEach($appState.settings.connections) { $connection in
                    ConnectionEditor(connection: $connection) { appState.remove(connection.id) }
                }
                Menu("Add Connection") {
                    ForEach(ConnectionPreset.allCases) { preset in
                        Button(preset.title) { appState.add(preset) }
                    }
                }
                .fixedSize()
            }
        }
        .formStyle(.grouped)
    }

    private var selectedID: Binding<UUID> {
        Binding(
            get: { appState.settings.selected?.id ?? UUID() },
            set: { appState.settings.selectedID = $0 }
        )
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let grant: () -> Void

    var body: some View {
        LabeledContent {
            if granted {
                Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Turn On…", action: grant)
            }
        } label: {
            Text(title)
            Text(detail)
        }
    }
}

private struct HotKeyRecorder: View {
    let title: String
    let combo: KeyCombo?
    let record: (KeyCombo) -> Void
    @State private var monitor: Any?

    var body: some View {
        LabeledContent(title) {
            Button(monitor == nil ? combo?.display ?? "Record shortcut" : "Press a shortcut…") {
                if monitor == nil { startRecording() } else { stopRecording() }
            }
        }
        .onDisappear(perform: { stopRecording() })
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            stopRecording()
        }
    }

    private func startRecording() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) != kVK_Escape, let combo = KeyCombo(event: event) {
                record(combo)
            }
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

private struct ConnectionEditor: View {
    @Binding var connection: ConnectionConfig
    let onDelete: () -> Void

    @State private var apiKey = ""

    var body: some View {
        DisclosureGroup(connection.name.isEmpty ? "Untitled" : connection.name) {
            TextField("Name", text: $connection.name)
            switch connection.kind {
            case let .api(baseURL, model, acceptsImages):
                TextField("Base URL", text: Binding(
                    get: { baseURL },
                    set: { connection.kind = .api(baseURL: $0, model: model, acceptsImages: acceptsImages) }
                ))
                TextField("Model", text: Binding(
                    get: { model },
                    set: { connection.kind = .api(baseURL: baseURL, model: $0, acceptsImages: acceptsImages) }
                ))
                SecureField("API key", text: $apiKey)
                    .onAppear { apiKey = Keychain.read(account: connection.id.uuidString) ?? "" }
                    .onChange(of: apiKey) { Keychain.write(apiKey, account: connection.id.uuidString) }
                Toggle("Model accepts images", isOn: Binding(
                    get: { acceptsImages },
                    set: { connection.kind = .api(baseURL: baseURL, model: model, acceptsImages: $0) }
                ))
            case let .command(command, format):
                VStack(alignment: .leading, spacing: 6) {
                    Text("Command")
                    TextField("Command", text: Binding(
                        get: { command },
                        set: { connection.kind = .command(command: $0, format: format) }
                    ), axis: .vertical)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)
                    .font(.system(.body, design: .monospaced))
                    Text("The prompt is sent on stdin. The reply is read from stdout. A screenshot path is in $WIELD_IMAGE.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Picker("Output", selection: Binding(
                    get: { format },
                    set: { connection.kind = .command(command: command, format: $0) }
                )) {
                    Text("Plain text").tag(CommandConnection.OutputFormat.text)
                    Text("Claude Code stream-json").tag(CommandConnection.OutputFormat.claudeStreamJSON)
                    Text("Goose stream-json").tag(CommandConnection.OutputFormat.gooseStreamJSON)
                }
            }
            Button("Delete Connection", role: .destructive, action: onDelete)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

struct VoiceSettings: View {
    let appState: AppState
    @State private var local: Bool?
    @State private var voices: [AVSpeechSynthesisVoice] = []

    var body: some View {
        @Bindable var preferences = appState.voice
        Form {
            Section("Voice control") {
                Picker("Activation", selection: $preferences.activation) {
                    Text("Hold-to-Talk").tag(VoiceActivationMode.holdToTalk)
                    Text("Toggle shortcut").tag(VoiceActivationMode.toggle)
                    Text("Wake Word").tag(VoiceActivationMode.wakeWord).disabled(true)
                }
                Text(preferences.activation == .toggle ? "Press once to speak and again to finish." : "Hold to speak. Release to finish.")
                HStack {
                    HotKeyRecorder(title: "Voice shortcut", combo: preferences.shortcut) { appState.setVoiceShortcut($0) }
                    if preferences.shortcut != nil { Button("Clear") { appState.setVoiceShortcut(nil) } }
                }
                if let error = preferences.error { Text(error).foregroundStyle(.red) }
                Picker("Default mode", selection: $preferences.mode) {
                    Text("Guide").tag(VoiceControlMode.guide)
                    Text("Act with preview").tag(VoiceControlMode.act)
                }
                Text(preferences.mode == .guide ? "Just show me. You control the app." : "Click to approve each change.")
                Text("Use the Voice menu or your shortcut. Each change needs a physical click. Wake word listening is unavailable.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Speech") {
                Toggle("Spoken replies", isOn: $preferences.spoken)
                if preferences.spoken {
                    Picker("Voice", selection: $preferences.voiceID) {
                        Text("System default").tag("")
                        ForEach(voices, id: \.identifier) { voice in
                            Text("\(voice.language) · \(voice.name)").tag(voice.identifier)
                        }
                    }
                    let available = preferences.voiceID.isEmpty || voices.contains { $0.identifier == preferences.voiceID }
                    HStack {
                        Button("Preview") {
                            VoiceSpeaker.shared.speak("Choose Export in the File menu.",
                                                      voiceID: preferences.voiceID.isEmpty ? nil : preferences.voiceID)
                        }.disabled(!available || NSWorkspace.shared.isVoiceOverEnabled)
                        Button("Stop") { VoiceSpeaker.shared.stop() }
                        if !available { Text("Choose another voice.") }
                        if NSWorkspace.shared.isVoiceOverEnabled { Text("VoiceOver is speaking for Wield.") }
                    }
                }
            }
            Section("Permissions") {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    ForEach(Permissions.VoicePermission.allCases, id: \.self) { permission in
                        VoicePermissionRow(permission: permission, status: Desktop.allowsLiveInput ? permission.status : .notRequested)
                    }
                }
                if let local { Text(Self.privacy(local)).font(.callout).foregroundStyle(.secondary) }
            }
        }
        .formStyle(.grouped)
        .task {
            guard Desktop.allowsLiveInput else { local = false; return }
            voices = AVSpeechSynthesisVoice.speechVoices().sorted { ($0.language, $0.name) < ($1.language, $1.name) }
            local = await Permissions.localSpeechAvailable()
        }
        .onDisappear { VoiceSpeaker.shared.stop() }
    }

    static func privacy(_ local: Bool) -> String {
        local ? "Wield doesn’t save audio. Speech is transcribed on this Mac. Your request and permitted screen context may go to your selected model."
              : "On-device speech is unavailable. Type your request instead."
    }
}

struct VoicePermissionRow: View {
    let permission: Permissions.VoicePermission
    let status: Permissions.VoiceStatus

    var body: some View {
        LabeledContent {
            switch status {
            case .denied: Button("Open System Settings", action: { permission.request() })
            case .notRequested: Button("Request Access", action: { permission.request() })
            case .allowed: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case .restricted: Image(systemName: "lock")
            }
        } label: {
            Text("\(permission.rawValue) · \(status.rawValue)")
            switch status {
            case .denied: Text("Turn on Wield in System Settings › Privacy & Security › \(permission.rawValue).")
            case .restricted: Text("Your administrator controls this setting.")
            default: Text(permission == .microphone ? "Allow Wield to hear you." : "Allow macOS to turn speech into text.")
            }
        }
    }
}
