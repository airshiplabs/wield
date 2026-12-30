#if WIELD_TEST_HOOKS
import AppKit
import WieldCore

@MainActor final class AgentsLifecycleProbe {
    private var model: AgentsModel?
    private let fixture = "com.airshiplabs.wield.fixture"

    func run(_ name: String, _ command: [String: Any]) throws -> [String: Any] {
        guard Headless.isOn, let root = Profile.verifyDirectory, let directory = MCPBridge.directory,
              !NSApp.isActive, Headless.windowsInView.isEmpty else { throw ControlError("Expected headless session") }
        if name == "agents-init" {
            guard model == nil, let executable = Bundle.main.executableURL,
                  let folder = command["home"] as? String, folder.hasPrefix("clients-"), !folder.contains("/"),
                  root.lastPathComponent.hasPrefix("wield-verify."),
                  root.deletingLastPathComponent().path == "/tmp",
                  root.resolvingSymlinksInPath().path == root.path
            else { throw ControlError("Expected temporary client home") }
            let home = root.appendingPathComponent(folder, isDirectory: true)
            guard home.resolvingSymlinksInPath() == root.resolvingSymlinksInPath().appendingPathComponent(folder, isDirectory: true)
            else { throw ControlError("Unexpected home link") }
            let current = AgentsModel(directory: directory, home: home, executable: executable)
            current.discover()
            guard current.loaded else { throw ControlError("Discovery failed") }
            model = current
            return ["installed": current.installed.map(\.rawValue).sorted(), "agentsCount": current.agents.count]
        }
        guard let model else { throw ControlError("Initialize agents first") }
        if name == "agents-apps" {
            model.setApps([
                (fixture, "Wield Fixture"), ("com.apple.TextEdit", "TextEdit"),
                ("com.apple.Terminal", "Shell"), ("com.agilebits.onepassword7", "Vault"),
                ("com.apple.MobileSMS", "Chat"), ("com.apple.systempreferences", "Preferences"),
                ("example.localized", "Courrier"), ("example.localized", "Example"),
                ("example.preferences", "Systemeinstellungen"),
            ])
            return ["applicationIDs": model.applicationIDs]
        }
        if name == "agents-pixels" { return try pixels(root, command) }

        guard let key = command["client"] as? String, let client = AgentClient(rawValue: key) else {
            throw ControlError("Unknown client")
        }
        let id = client == .custom ? "test-agent" : key
        func find() -> MCPPolicy.Agent? { model.agents.first { $0.id == id } }
        var result = [String: Any]()
        switch name {
        case "agents-connect":
            guard find() == nil else { throw ControlError("Already registered") }
            let manual = !client.automatic
            model.connect(client, draft: MCPPolicy.Agent(id: id, tokenHash: ""), manual: manual)
            guard let agent = find() else { throw ControlError("Registration failed") }
            if manual { result["snippet"] = try model.patcher.snippet(client, hash: agent.tokenHash) }
        case "agents-update":
            guard let agent = find(), let readOnly = command["readOnly"] as? Bool,
                  model.applicationIDs.contains(fixture) else { throw ControlError("Expected fixture policy") }
            var update = agent
            update.apps = [fixture]
            update.readOnly = readOnly
            model.update(agent, to: update)
        case "agents-disconnect":
            guard let agent = find() else { throw ControlError("Missing registration") }
            model.disconnect(client, agent: agent)
            result["connected"] = MCPBridge.connected(agent)
        case "agents-status":
            if command["retry"] as? Bool == true, let agent = find() { model.retry(agent) }
        default: throw ControlError("Unknown agents command")
        }
        if let agent = find() {
            let offset = command["offsetSeconds"] as? Double ?? 0
            result["status"] = model.status(agent, now: .now.addingTimeInterval(offset))
            result["connected"] = MCPBridge.connected(agent)
            result["agentId"] = agent.id
            result["tokenHash"] = agent.tokenHash
            result["apps"] = agent.apps.sorted()
            result["readOnly"] = agent.readOnly
        }
        result["agentsCount"] = model.agents.count
        result["notice"] = model.notice
        return result
    }

    // Decode the returned PNG independently of the renderer. The caller supplies
    // the fixture's password field in window-relative coordinates.
    private func pixels(_ root: URL, _ command: [String: Any]) throws -> [String: Any] {
        let data = try Data(contentsOf: root.appendingPathComponent("lifecycle.png"))
        guard let image = NSBitmapImageRep(data: data), let rect = command["rect"] as? [Double],
              rect.count == 4, rect.allSatisfy({ (0...1).contains($0) }),
              rect[0] < rect[2], rect[1] < rect[3] else { throw ControlError("Invalid image or rectangle") }
        let width = Double(image.pixelsWide), height = Double(image.pixelsHigh)
        let left = Int(rect[0] * width), right = Int(ceil(rect[2] * width))
        let top = Int(rect[1] * height), bottom = Int(ceil(rect[3] * height))
        // Read encoded samples. Device RGB conversion maps the fixture's 128 gray to 146.
        guard image.colorSpace.colorSpaceModel == .rgb, image.bitsPerSample == 8,
              image.samplesPerPixel == (image.hasAlpha ? 4 : 3), !image.bitmapFormat.contains(.alphaFirst)
        else { throw ControlError("Expected 8-bit RGB or RGBA") }
        var pixel = [0, 0, 0, 255]
        var rgba = Data()
        for y in top..<bottom {
            for x in left..<right {
                image.getPixel(&pixel, atX: x, y: y)
                for value in pixel { rgba.append(UInt8(value)) }
            }
        }
        return ["rgba": rgba.base64EncodedString(), "width": width, "height": height]
    }
}
#endif
