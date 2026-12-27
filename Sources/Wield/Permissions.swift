import AppKit
import AVFoundation
import Speech
import ApplicationServices
@preconcurrency import ScreenCaptureKit

@MainActor
enum Permissions {
    static var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    static var screenRecordingGranted: Bool {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return false }
        #endif
        return CGPreflightScreenCaptureAccess()
    }

    static func promptForAccessibility() {
        #if WIELD_TEST_HOOKS
        if Headless.isOn { return }
        #endif
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    // On recent macOS, CGRequestScreenCaptureAccess can return without a prompt and without
    // listing Wield in System Settings. A real ScreenCaptureKit query does both.
    static func promptForScreenRecording() async {
        if CGRequestScreenCaptureAccess() { return }
        _ = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    static func openScreenRecordingSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
    }

    private static func open(_ settingsURL: String) {
        guard let url = URL(string: settingsURL) else { return }
        NSWorkspace.shared.open(url)
    }
}


extension Permissions {
    enum VoiceStatus: String, CaseIterable {
        case notRequested = "Not requested", allowed = "Allowed", denied = "Denied", restricted = "Restricted"
    }

    @MainActor enum VoicePermission: String, CaseIterable {
        case microphone = "Microphone", speech = "Speech Recognition"

        var status: VoiceStatus { self == .microphone ? microphoneStatus : speechRecognitionStatus }

        var pane: String {
            "x-apple.systempreferences:com.apple.preference.security?Privacy_" +
                (self == .microphone ? "Microphone" : "SpeechRecognition")
        }

        func request() {
            guard Desktop.allowsLiveInput else { return }
            switch status {
            case .denied: Permissions.open(pane)
            case .notRequested:
                switch self {
                case .microphone: AVCaptureDevice.requestAccess(for: .audio) { _ in }
                case .speech: SFSpeechRecognizer.requestAuthorization { _ in }
                }
            case .restricted, .allowed: break
            }
        }
    }

    static var microphoneStatus: VoiceStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined: .notRequested
        case .authorized: .allowed
        case .denied: .denied
        default: .restricted
        }
    }

    static var speechRecognitionStatus: VoiceStatus {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .notDetermined: .notRequested
        case .authorized: .allowed
        case .denied: .denied
        default: .restricted
        }
    }

    static func localSpeechAvailable() async -> Bool {
        #if arch(arm64)
        if #available(macOS 26, *), SpeechTranscriber.isAvailable,
           let locale = await SpeechTranscriber.supportedLocale(equivalentTo: .current),
           await SpeechTranscriber.installedLocales.contains(locale) { return true }
        #endif
        guard let recognizer = SFSpeechRecognizer() else { return false }
        return recognizer.isAvailable && recognizer.supportsOnDeviceRecognition
    }
}
