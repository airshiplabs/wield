import Foundation
import WieldCore

func milliseconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
}

func routing() -> [Double] {
    let apps = (1...100).map {
        RuleRouter.App(name: "App \($0)", bundleID: "example.app\($0)", isRunning: $0.isMultiple(of: 2))
    }
    let menus = (1...119).map { MenuCommand(title: "Command \($0)") } + [MenuCommand(title: "Print Preview")]
    let titles = (1...49).map { "Title \($0)" } + ["Privacy & Security"]
    let router = RuleRouter(apps: apps, uiTitles: titles, menus: menus)
    let corpus: [(String, RuleRouter.Intent?)] = [
        ("stop", .control(.stop)), ("pause", .control(.pause)), ("resume", .control(.resume)),
        ("cancel", .control(.cancel)), ("undo", .control(.undo)),
        ("left half", .layout(.leftHalf)), ("move window to right half", .layout(.rightHalf)),
        ("fill window", .layout(.fill)), ("center window", .layout(.center)),
        ("menu Command 119", .menu(menus[118])), ("menu Print", .menu(menus[119])),
        ("menu Command", nil), ("open App 1", .openApp(apps[0])), ("focus App 100", .focusApp(apps[99])),
        ("switch to App 2", .focusApp(apps[1])), ("launch App 99", .openApp(apps[98])),
        ("close the dialog", nil), ("open privacy & security", nil), ("focus App 1", nil), ("Title 49", nil),
    ]
    var times = [Double]()
    for index in 0..<5500 {
        let (utterance, expected) = corpus[index % corpus.count]
        let start = ContinuousClock.now
        let intent = router.route(utterance)
        let elapsed = milliseconds(.now - start)
        precondition(intent == expected, "Unexpected route for \(utterance)")
        if index >= 500 { times.append(elapsed) }
    }
    return times
}

@MainActor func protocolCalls() async throws -> [Double] {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    let audit = MCPAuditLog(path: file.path)
    let server = MCPProtocol()
    let initialize = MCPProtocol.json(["jsonrpc": "2.0", "id": 1, "method": "initialize",
                                       "params": ["protocolVersion": "2025-06-18"]])
    let ready = MCPProtocol.json(["jsonrpc": "2.0", "method": "notifications/initialized"])
    for message in [initialize, ready] {
        _ = await server.respond(message) { _ in preconditionFailure("Unexpected tool call") }
    }
    let request = MCPProtocol.json(["jsonrpc": "2.0", "id": 2, "method": "tools/call",
                                    "params": ["name": "look", "arguments": ["max_elements": 250]]])
    let payload = ["elements": (1...250).map { ["id": $0, "label": "Item \($0)"] as [String: Any] }]
    let target = StepTarget(appPID: 1234567, appName: "Fixture", bundleIdentifier: "example",
                            kind: .button, label: "Show", isSecure: false, takesText: false,
                            frame: CGRect(x: 5, y: 5, width: 60, height: 30), place: .native)
    var times = [Double]()
    for index in 0..<2200 {
        let start = ContinuousClock.now
        let reply = await server.respond(request) { call in
            precondition(call.tool == .look)
            return MCPResult(MCPProtocol.fenced(payload))
        }
        let verdict = MCPPolicy.judge(.press(control: 1), target: target, changed: false)
        try audit.append(agent: "bench", bundle: "example", kind: .look, control: nil, verdict: .auto)
        let elapsed = milliseconds(.now - start)
        precondition(verdict == .run && reply?.range(of: Data("Item 250".utf8)) != nil)
        if index >= 200 { times.append(elapsed) }
    }
    return times
}

let samples = ["RuleRouter": routing(), "MCPProtocol": try await protocolCalls()]
if CommandLine.arguments.dropFirst() == ["--markdown"] {
    print("| Metric | Samples | p50 ms | p95 ms | p99 ms | Max ms |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    for (name, times) in samples.sorted(by: { $0.key < $1.key }) {
        let sorted = times.sorted()
        let middle = sorted.count / 2
        let median = (sorted[middle - 1] + sorted[middle]) / 2
        let tail = [95, 99, 100].map { sorted[sorted.count * $0 / 100 - 1] }
        let values = ([median] + tail).map { String(format: "%.6f", $0) }
        print("| \(name) | \(sorted.count) | \(values.joined(separator: " | ")) |")
    }
} else {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    FileHandle.standardOutput.write(try encoder.encode(samples))
}
