import AppKit
import ApplicationServices
import Foundation
import Testing
import WieldCore
@testable import Wield

@Suite struct MCPLookGrantTests {
    @Test @MainActor func lookWithNoCapturedViewClearsGrantThroughExecutor() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wield-look-grant-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let finder = try #require(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first)
        let bundle = try #require(finder.bundleIdentifier)
        let reader = ElementReader()
        let captured = makeCapturedWindow(app: finder, bundle: bundle)
        reader.suppliedMCPWindow = { _, _ in captured }
        reader.suppliedStillFront = { _ in true }

        var agent = MCPPolicy.Agent(id: "test", tokenHash: "hash")
        agent.apps = [bundle]
        agent.readOnly = false
        let executor = MCPToolExecutor(
            agent: agent,
            reader: reader,
            directory: directory,
            activity: nil,
            authorized: { true }
        )
        executor.frontOverride = finder
        executor.grant = MCPPolicy.Grant(window: captured.identity, start: MCPToolExecutor.now)
        let approved = executor.grant?.use(window: captured.identity, now: MCPToolExecutor.now)
        #expect(approved == true)

        let look = try #require(MCPCall(name: "look", arguments: ["ocr": "never"]))
        let looked = await executor.execute(look)
        #expect(looked.failed == false)
        #expect(executor.grant == nil)

        let click = try #require(MCPCall(name: "batch", arguments: [
            "steps": [["tool": "click", "id": 1]],
        ]))
        let stepped = await executor.execute(click)
        #expect(stepped.failed == true)
        #expect(stepped.text.contains("Session approval required"))
    }
}

@MainActor
private func makeCapturedWindow(app: NSRunningApplication, bundle: String) -> MCPWindow {
    let bounds = CGRect(x: 0, y: 0, width: 200, height: 120)
    let capture = ActCapture(
        context: PointContext(appName: app.localizedName ?? "Finder"),
        pid: app.processIdentifier,
        app: app,
        edit: nil,
        controls: [:],
        isMCP: true
    )
    return MCPWindow(
        capture: capture,
        bundle: bundle,
        bounds: bounds,
        controls: [],
        cut: false,
        window: AXElementBox(element: AXUIElementCreateSystemWide()),
        needsOCR: false
    )
}
