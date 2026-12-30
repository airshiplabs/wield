import AppKit

if CommandLine.arguments.dropFirst().contains("--mcp") {
    MCPBridge.run()
    exit(0)
}

#if WIELD_TEST_HOOKS
if CommandLine.arguments.contains("--bench-vision") {
    guard Headless.isOn else { exit(2) }
    DispatchQueue.global().async {
        do {
            let samples = try BenchProbe.run()
            FileHandle.standardOutput.write(try JSONEncoder().encode(samples))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("BenchProbe --bench-vision failed: \(error)\n".utf8))
            exit(1)
        }
    }
    RunLoop.main.run()
    exit(1)
}

if Headless.isOn && (CommandLine.arguments.contains("--verify-voice-ui") || CommandLine.arguments.contains("--verify-about-window")) {
    _ = NSApplication.shared
    Task { @MainActor in
        do {
            let observations: [String: Bool]
            if CommandLine.arguments.contains("--verify-about-window") {
                observations = try await AboutWindow().probe()
            } else if CommandLine.arguments.contains("agents_settings") {
                observations = try await AgentsSettingsProbe.run()
            } else if CommandLine.arguments.contains("voice_integration") {
                observations = try await VoiceIntegrationProbe.run()
            } else if CommandLine.arguments.contains("grounding_pixels") {
                observations = try await GroundingProbe.pixels()
            } else {
                observations = try await VoiceUIProbe.run(settings: CommandLine.arguments.contains("voice_settings"))
            }
            FileHandle.standardOutput.write(try JSONEncoder().encode(observations))
            exit(0)
        } catch { exit(1) }
    }
    RunLoop.main.run()
    exit(1)
}

if Headless.isOn && CommandLine.arguments.contains("--verify-voice-audio") {
    Task { @MainActor in
        do {
            let observations = try await VoiceAudioProbe.run()
            FileHandle.standardOutput.write(try JSONEncoder().encode(observations))
            exit(0)
        } catch { exit(1) }
    }
    RunLoop.main.run()
    exit(1)
}
#endif

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.run()
