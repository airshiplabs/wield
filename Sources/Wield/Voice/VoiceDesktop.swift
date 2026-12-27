import AppKit
import WieldCore

/// One immutable, already classified observation. Recheck the AX identity before using it.
@MainActor
struct VoiceScene {
    let id = UUID()
    let target: StepTarget
    let context: PointContext
    let menus: [ClosedMenuReader.Entry]
    let apps: [RuleRouter.App]
    let titles: [String]
    let current: () async -> Bool
    let execute: (ActionStep, VoiceAuthorization) async throws -> Bool

    func local(_ text: String) -> ActionStep? {
        let router = RuleRouter(apps: apps, uiTitles: titles, menus: menus.map(\.command))
        switch router.route(text) {
        case let .layout(value): return .windowLayout(value)
        case .control(.undo): return .windowLayout(.restore)
        case let .openApp(app): return .openApp(bundleID: app.bundleID, name: app.name)
        case let .focusApp(app): return .focusApp(bundleID: app.bundleID, name: app.name)
        case let .menu(item):
            guard let path = menus.first(where: { $0.command == item })?.path, let id = target.bundleIdentifier else { return nil }
            return .menu(path: path, appBundleID: id)
        default: return nil
        }
    }
}

@MainActor
final class VoiceDesktop {
    private let reader: ElementReader
    private let menus: ClosedMenuReader
    private let layout: WindowLayoutExecutor
    private var version: UInt64 = 0

    init(_ reader: ElementReader) {
        self.reader = reader
        menus = ClosedMenuReader(reader: reader)
        layout = WindowLayoutExecutor(reader: reader)
    }

    /// Version each observation, including a changed menu in the same application.
    private func commands(_ pid: pid_t) async -> [ClosedMenuReader.Entry] {
        version += 1
        let requested = version
        for _ in 0..<4 {
            guard !Task.isCancelled, version == requested,
                  let page = await menus.scan(pid: pid, menuVersion: requested) else { break }
            // Even a capped scan contains usable paths. Dispatch resolves each
            // component again and requires one enabled match in the live menu.
            if page.complete { return page.entries }
        }
        return []
    }

    private static func applications() async -> [URL: RuleRouter.App] {
        var result = await Task.detached(priority: .utility) {
            var list: [URL: RuleRouter.App] = [:]
            let fm = FileManager.default
            for dir in fm.urls(for: .applicationDirectory, in: [.systemDomainMask, .localDomainMask, .userDomainMask]) {
                let urls = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                for url in urls ?? [] where url.pathExtension == "app" {
                    guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
                    list[url] = .init(name: url.deletingPathExtension().lastPathComponent, bundleID: id, isRunning: false)
                }
            }
            return list
        }.value
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let url = app.bundleURL, let name = app.localizedName, let id = app.bundleIdentifier else { continue }
            result[url] = .init(name: name, bundleID: id, isRunning: true)
        }
        return result.filter { $0.value.bundleID != Bundle.main.bundleIdentifier }
    }

    func scene(for text: String, picture: Bool) async -> VoiceScene? {
        let scan: WindowScan
        let context: PointContext
        if picture {
            guard let grounded = try? await reader.groundActiveWindow() else { return nil }
            scan = grounded.scan
            var window = grounded.context()
            window.windowTitle = [window.windowTitle, scan.bundleID].compactMap { $0 }.joined(separator: " · ")
            context = window
        } else {
            guard let current = await reader.captureActiveWindow() else { return nil }
            scan = current
            context = PointContext(appName: scan.appName)
        }
        let words = text.lowercased().split(whereSeparator: \.isWhitespace)
        let apps = ["open", "launch", "switch", "focus"].contains(String(words.first ?? "")) ? await Self.applications() : [:]
        let entries = picture || words.first == "menu" ? await commands(scan.pid) : []
        let target = StepTarget(appPID: scan.pid, appName: scan.appName, bundleIdentifier: scan.bundleID,
                                kind: nil, label: nil, isSecure: false, takesText: false, frame: scan.bounds, place: .native)
        return VoiceScene(target: target, context: context, menus: entries, apps: Array(apps.values),
                          titles: scan.controls.compactMap { $0.point.label },
                          current: { [reader] in await reader.stillCurrent(scan) }) { [self] step, approval in
            let pid = scan.pid
            func authorized() -> Bool {
                Desktop.allowsLiveInput && !Task.isCancelled && approval.permits(step, pid: pid) &&
                    NSWorkspace.shared.frontmostApplication?.processIdentifier == pid &&
                    !SensitiveApps.contains(bundleIdentifier: scan.bundleID, name: scan.appName)
            }
            guard authorized(), await reader.stillCurrent(scan), authorized() else { return false }
            switch step {
            case let .windowLayout(intent):
                return await layout.apply(intent, pid: pid, approval: approval, scan: scan)
            case let .menu(path, bundle):
                guard bundle == scan.bundleID, entries.filter({ $0.path == path }).count == 1,
                      await reader.stillCurrent(scan), authorized() else { return false }
                return await menus.pressMenuItem(path: path, pid: pid, approval: approval, scan: scan)
            case let .openApp(id, name), let .focusApp(id, name):
                guard let (url, app) = apps.first(where: { $0.value.bundleID == id && $0.value.name == name }),
                      !SensitiveApps.contains(bundleIdentifier: id, name: name),
                      Bundle(url: url)?.bundleIdentifier == id, NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) == url,
                      authorized() else { return false }
                return await Desktop.switchApplication(url: url, bundleID: id, launch: !app.isRunning)
            case let .key(key, modifiers):
                guard scan.hasFocus, !HotKeyCenter.shared.heldChords.contains(.init(keyCode: key.keyCode, modifiers: modifiers)) else { return false }
                return try await InputPoster.press(key, modifiers: modifiers, into: pid) == nil
            case let .scroll(at, lines):
                guard await reader.canScroll(at, in: scan), authorized(),
                      try await InputPoster.move(to: at) == nil, await reader.canScroll(at, in: scan), authorized() else { return false }
                return try await InputPoster.scroll(at: at, lines: lines) == nil
            default: return false
            }
        }
    }
}
