import AppKit
import os
import WieldCore

/// All cursor state and AX objects are confined to the supplied reader's queue.
/// The coordinator increments menuVersion on invalidation. Keep only the active menu.
final class ClosedMenuReader: @unchecked Sendable {
    struct Entry: Sendable, Equatable {
        let path: [String]
        let command: MenuCommand
    }
    struct Snapshot: Sendable {
        var entries: [Entry] = []
        /// Complete means no pending work. A truncated result may omit entire submenus.
        var complete = false
        var truncated = false
    }
    private struct Cursor {
        let pid: pid_t
        let version: UInt64
        let root: AXUIElement
        var pending: [(AXUIElement, [String])]
        var snapshot = Snapshot()
        var visited = 0
    }
    private let reader: ElementReader
    private var cursor: Cursor?

    init(reader: ElementReader) { self.reader = reader }

    private func menuBar(_ pid: pid_t) -> AXUIElement? {
        guard let (app, _) = reader.activeApplication(pid: pid) else { return nil }
        return reader.element(app, kAXMenuBarAttribute)
    }

    private func children(_ node: AXUIElement) -> [AXUIElement]? {
        switch reader.read(node, kAXChildrenAttribute) {
        case .failed: return nil
        case .none: return []
        case .value(let value): return value as? [AXUIElement]
        }
    }

    private func shortcut(_ node: AXUIElement) -> String? {
        guard let key = reader.string(node, kAXMenuItemCmdCharAttribute), key.count == 1,
              !key.allSatisfy(\.isWhitespace),
              let raw = reader.copy(node, kAXMenuItemCmdModifiersAttribute) as? UInt32 else { return nil }
        let flags = AXMenuItemModifiers(rawValue: raw)
        guard flags.subtracting([.control, .option, .shift, .noCommand]).isEmpty else { return nil }
        var value = ""
        if flags.contains(.control) { value += "⌃" }
        if flags.contains(.option) { value += "⌥" }
        if flags.contains(.shift) { value += "⇧" }
        if !flags.contains(.noCommand) { value += "⌘" }
        return value + key.uppercased()
    }

    func scan(pid: pid_t, menuVersion: UInt64, budget: Duration = .milliseconds(150)) async -> Snapshot? {
        await reader.onQueue { [self] in
            guard let root = menuBar(pid) else { cursor = nil; return nil }
            if cursor?.pid != pid || cursor?.version != menuVersion || cursor?.root != root {
                cursor = Cursor(pid: pid, version: menuVersion, root: root, pending: [(root, [])])
            }
            guard var state = cursor else { return nil }
            cursor = nil
            let deadline = ContinuousClock.now + min(budget, .milliseconds(150))
            while ContinuousClock.now < deadline, let (node, path) = state.pending.popLast() {
                state.visited += 1
                var owner: pid_t = 0
                guard AXUIElementGetPid(node, &owner) == .success, owner == pid, reader.canReadText(node),
                      let role = reader.string(node, kAXRoleAttribute) else { return nil }
                guard path.count < 16, let items = children(node) else {
                    state.snapshot.truncated = true
                    continue
                }
                var next = path
                if role == kAXMenuItemRole || role == kAXMenuBarItemRole {
                    guard let title = reader.string(node, kAXTitleAttribute), !title.isEmpty else { continue }
                    next.append(title)
                    if role == kAXMenuItemRole && items.isEmpty && reader.copy(node, kAXEnabledAttribute) as? Bool == true {
                        state.snapshot.entries.append(Entry(path: next, command: MenuCommand(title: title, shortcut: shortcut(node))))
                    }
                }
                // Reserve space for siblings already queued. Never enqueue more than we can visit.
                let capacity = 4096 - state.visited - state.pending.count
                if items.count > capacity { state.snapshot.truncated = true }
                state.pending.append(contentsOf: items.prefix(capacity).reversed().map { ($0, next) })
            }
            state.snapshot.complete = state.pending.isEmpty
            cursor = state
            return state.snapshot
        }
    }

    func pressMCPItem(_ entry: Entry, view: MCPWindow, authorized: @escaping @Sendable () -> Bool) async -> Bool {
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        return await withTaskCancellationHandler {
            await press(path: entry.path, pid: view.capture.pid) { [reader] item in
                reader.current(view) && self.shortcut(item) == entry.command.shortcut
                    && authorized() && !cancelled.withLock { $0 }
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
    }

    /// Never press cached AX handles. Check the exact command immediately before AXPress.
    func pressMenuItem(path: [String], pid: pid_t, approval: VoiceAuthorization? = nil, scan: WindowScan? = nil) async -> Bool {
        guard approval != nil || !path.contains(where: { MenuCommand(title: $0).requiresHardwareApproval }) else { return false }
        return await press(path: path, pid: pid) { [reader] _ in
            guard let approval else { return true }
            guard let scan, reader.matchesOnQueue(scan),
                  let app = reader.activeApplication(pid: pid)?.1.bundleIdentifier else { return false }
            return approval.permits(.menu(path: path, appBundleID: app), pid: pid)
        }
    }

    private func press(path: [String], pid: pid_t, permitted: @escaping @Sendable (AXUIElement) -> Bool) async -> Bool {
        guard !Task.isCancelled else { return false }
        return await reader.onQueue { [self] in
            guard path.count >= 2, path.count <= 16,
                  let root = menuBar(pid), let cursor, cursor.pid == pid, cursor.root == root,
                  cursor.snapshot.entries.filter({ $0.path == path }).count == 1 else { return false }
            var parent = root
            for (index, name) in path.enumerated() {
                guard let siblings = children(parent) else { return false }
                let matches = siblings.filter { item in
                    reader.canReadText(item) && reader.string(item, kAXTitleAttribute) == name
                }
                guard matches.count == 1, let item = matches.first,
                      reader.allowedApp(for: item, pid: pid) != nil, let nested = children(item) else { return false }
                if index == path.count - 1 {
                    guard nested.isEmpty, reader.string(item, kAXRoleAttribute) == kAXMenuItemRole,
                          reader.copy(item, kAXEnabledAttribute) as? Bool == true,
                          menuBar(pid) == root, reader.string(item, kAXTitleAttribute) == name else { return false }
                    guard permitted(item) else { return false }
                    self.cursor = nil
                    return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
                }
                guard nested.count == 1, let menu = nested.first, reader.string(menu, kAXRoleAttribute) == kAXMenuRole else { return false }
                parent = menu
            }
            return false
        }
    }
}
