import AppKit
import WieldCore

/// All cursor state and AX objects are confined to the supplied reader's queue.
/// The coordinator increments menuVersion on invalidation. Keep only the active menu.
final class ClosedMenuReader: @unchecked Sendable {
    struct Entry: Sendable {
        let path: [String]
        let command: MenuCommand
    }
    struct Snapshot: Sendable {
        var entries: [Entry] = []
        var complete = false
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
                guard state.visited <= 4096, path.count < 16 else { return nil }
                var owner: pid_t = 0
                guard AXUIElementGetPid(node, &owner) == .success, owner == pid, reader.canReadText(node),
                      let role = reader.string(node, kAXRoleAttribute), let items = children(node),
                      items.count + state.pending.count + state.visited <= 4096 else { return nil }
                var next = path
                if role == kAXMenuItemRole || role == kAXMenuBarItemRole {
                    guard let title = reader.string(node, kAXTitleAttribute), !title.isEmpty else { continue }
                    next.append(title)
                    if role == kAXMenuItemRole && items.isEmpty && reader.copy(node, kAXEnabledAttribute) as? Bool == true {
                        state.snapshot.entries.append(Entry(path: next, command: MenuCommand(title: title)))
                    }
                }
                state.pending.append(contentsOf: items.reversed().map { ($0, next) })
            }
            state.snapshot.complete = state.pending.isEmpty
            cursor = state
            return state.snapshot
        }
    }

    /// Never press cached AX handles. Risky paths stay unavailable until the approval coordinator is wired.
    func pressMenuItem(path: [String], pid: pid_t) async -> Bool {
        await reader.onQueue { [self] in
            guard path.count >= 2, path.count <= 16,
                  !path.contains(where: { MenuCommand(title: $0).requiresHardwareApproval }),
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
