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

        var agent = MCPPolicy.Agent(id: "test", tokenHash: "hash")
        agent.apps = ["com.example.Notes"]
        agent.readOnly = false
        let executor = MCPToolExecutor(
            agent: agent,
            reader: ElementReader(),
            directory: directory,
            activity: nil,
            authorized: { true }
        )
        let captured = makeCapturedWindow()
        executor.grant = MCPPolicy.Grant(window: captured.identity, start: MCPToolExecutor.now)
        let approved = executor.grant?.use(window: captured.identity, now: MCPToolExecutor.now)
        #expect(approved == true)

        await executor.applyLookGrant(captured: captured)

        #expect(executor.grant == nil)
        let reused = executor.grant?.use(window: captured.identity, now: MCPToolExecutor.now) == true
        #expect(reused == false)
    }
}

@MainActor
private func makeCapturedWindow() -> MCPWindow {
    let app = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }
        ?? NSRunningApplication.current
    let bounds = CGRect(x: 0, y: 0, width: 200, height: 120)
    let capture = ActCapture(
        context: PointContext(appName: "Notes"),
        pid: app.processIdentifier,
        app: app,
        edit: nil,
        controls: [:],
        isMCP: true
    )
    return MCPWindow(
        capture: capture,
        bundle: "com.example.Notes",
        bounds: bounds,
        controls: [],
        cut: false,
        window: AXElementBox(element: AXUIElementCreateSystemWide()),
        needsOCR: false
    )
}
