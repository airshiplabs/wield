import SwiftUI
import WieldCore

@MainActor final class ActivityWindowController: NSObject, NSWindowDelegate {
    private(set) var window: NSWindow?

    func show(activity: ActivityController, settings: @escaping () -> Void) {
        if window == nil {
            let created = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 720, height: 560),
                                   styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            created.contentMinSize = NSSize(width: 520, height: 400)
            created.title = "Wield Activity"
            created.isRestorable = false
            created.isReleasedWhenClosed = false
            created.delegate = self
            created.center()
            window = created
        }
        guard let window else { return }
        if !window.isVisible {
            window.contentView = NSHostingView(rootView: ActivityView(activity: activity, settings: settings))
        }
        Desktop.activateApp()
        Desktop.show(window)
        Desktop.giveKeys(to: window)
    }

    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
    }
}

struct ActivityFilter: Equatable {
    var source: ActivitySurface?
    var app: String?
    var result: ActivityOutcome?
    var query = ""

    func includes(_ row: ActivityRecord) -> Bool {
        row.matches(query: query, source: source, app: app, result: result)
    }
}

struct ActivityView: View {
    let activity: ActivityController
    let settings: () -> Void
    var board: NSPasteboard?
    @State var filter = ActivityFilter()
    @State var expanded: UUID?
    @State var selection: UUID?
    @State private var confirmation: ActivityConfirmation?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if WIELD_TEST_HOOKS
    var simulateReducedMotion = false
    var reportActions: (@MainActor (CGRect) -> Void)?
    private var stationary: Bool { simulateReducedMotion || reduceMotion }
    #else
    private var stationary: Bool { reduceMotion }
    #endif
    @State private var feedback = ""
    @State private var today = Date.now
    @FocusState private var searching: Bool
    @FocusState private var inList: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if activity.pendingPurge || activity.loadFailed {
                ActivityProblem(activity: activity)
            } else if !activity.enabled {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Activity history is off").font(.title2.bold())
                    Text(verbatim: activity.explanation)
                    Text("The separate agent security log stays on.").foregroundStyle(.primary)
                    Button("Turn On Activity History") { activity.enable() }.buttonStyle(.borderedProminent)
                    settingsButton
                }.frame(maxWidth: 360, alignment: .leading)
            } else {
                ActivityProblem(activity: activity)
                if activity.updating { ProgressView("Updating activity…").controlSize(.small) }
                if activity.records.isEmpty {
                    if !activity.updating {
                        Text("No activity yet").font(.title2.bold())
                        Text(verbatim: "New actions will appear here. History stays on this Mac for up to \(activity.retention.rawValue) days.")
                        settingsButton
                    }
                } else {
                    timeline(activity.records.filter(filter.includes))
                }
            }
        }
        .padding(16)
        .transaction { if stationary { $0.disablesAnimations = true } }
        .coordinateSpace(name: "ActivityContent")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { today = activity.clock(); activity.opened() }
        .onDisappear { activity.closed() }
        .onChange(of: activity.reset) { filter = ActivityFilter(); selection = nil; expanded = nil; feedback = "" }
        .onChange(of: activity.records.isEmpty) {
            if activity.records.isEmpty { expanded = nil; selection = nil; feedback = "" }
        }
        .onChange(of: activity.notice) { if let notice = activity.notice { announce(notice) } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in refresh() }
        .sheet(item: $confirmation) { ActivitySheet(intent: $0, activity: activity) }
        .environment(\.openURL, OpenURLAction { _ in .discarded })
    }

    private var settingsButton: some View {
        Button("Activity Settings…", action: settings)
    }

    private func refresh() {
        today = activity.clock()
        activity.reload()
    }

    private var filters: some View {
        HStack(spacing: 8) {
            Picker("Source", selection: $filter.source) {
                Text("All").tag(ActivitySurface?.none)
                ForEach(ActivitySurface.allCases, id: \.self) { value in
                    Text(verbatim: value.title).tag(Optional(value))
                }
            }.pickerStyle(.segmented).labelsHidden()
            Menu("Filters") {
                let apps = Set(activity.records.compactMap(\.appName)).sorted()
                if !apps.isEmpty {
                    Picker("App", selection: $filter.app) {
                        Text("All Apps").tag(String?.none)
                        ForEach(apps, id: \.self) { app in Text(verbatim: app).tag(Optional(app)) }
                    }
                }
                Picker("Result", selection: $filter.result) {
                    Text("All Results").tag(ActivityOutcome?.none)
                    ForEach(ActivityOutcome.allCases, id: \.self) { value in
                        Text(verbatim: value.title).tag(Optional(value))
                    }
                }
            }.fixedSize()
        }
    }

    @ViewBuilder private func timeline(_ rows: [ActivityRecord]) -> some View {
        filters
        TextField("Search Activity", text: $filter.query)
            .textFieldStyle(.roundedBorder)
            .focused($searching)
            .onExitCommand { filter.query = "" }
            .background {
                Button("Find") { searching = true }.keyboardShortcut("f").opacity(0).accessibilityHidden(true)
            }
        if rows.isEmpty {
            VStack(spacing: 8) {
                Text("No matching activity").font(.headline)
                Button("Reset Filters") { filter = ActivityFilter() }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            list(rows)
        }
        Divider()
        HStack {
            Text(verbatim: feedback.isEmpty ? count(rows.count) : feedback).foregroundStyle(.primary)
            Spacer()
            settingsButton
            Button("Clear History…", role: .destructive) { confirmation = .clear }.disabled(activity.busy)
        }
        .onChange(of: rows.map(\.id)) { before, after in
            if let expanded, !after.contains(expanded) { self.expanded = nil }
            if let selection, let index = before.firstIndex(of: selection), !after.contains(selection) {
                self.selection = after.isEmpty ? nil : after[min(index, after.count - 1)]
            }
            feedback = ""
            announce(count(rows.count))
        }
    }

    private func count(_ number: Int) -> String { number == 1 ? "1 entry" : "\(number) entries" }

    private func list(_ rows: [ActivityRecord]) -> some View {
        let groups = Dictionary(grouping: rows) { Calendar.current.startOfDay(for: $0.timestamp) }
        return List(selection: $selection) {
            ForEach(groups.keys.sorted(by: >), id: \.self) { day in
                Section {
                    ForEach(groups[day] ?? []) { row in
                        entry(row).tag(row.id)
                    }
                } header: {
                    Text(verbatim: heading(day)).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
                }
            }
        }
        .listStyle(.inset)
        .focused($inList)
        .onKeyPress(keys: [.return, .rightArrow, .leftArrow, .delete, .deleteForward, "c"]) { key in
            guard inList, !searching, let row = rows.first(where: { $0.id == selection }) else { return .ignored }
            switch key.key {
            case .return: toggle(row)
            case .rightArrow: expanded = row.id
            case .leftArrow: expanded = nil
            case .delete, .deleteForward: confirmation = .delete(row)
            case "c" where key.modifiers == .command: copy(row)
            default: return .ignored
            }
            return .handled
        }
    }

    private func heading(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: today) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }
        return date.formatted(date: .long, time: .omitted)
    }

    private func entry(_ row: ActivityRecord) -> some View {
        let open = expanded == row.id
        let time = row.timestamp.formatted(date: .omitted, time: .shortened)
        let context = "\(row.surface.title), \(row.actionKind.title), \(time)"
        return VStack(alignment: .leading, spacing: 8) {
            Button { toggle(row) } label: {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .frame(width: 12).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: row.actionKind.title).fontWeight(.medium)
                        Text(verbatim: row.summary).font(.callout).foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Text(verbatim: time).monospacedDigit().fixedSize()
                }.frame(minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "\(row.actionKind.title), \(row.summary), \(time)"))
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            if open {
                Text(verbatim: row.details).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Copy Details") { copy(row) }
                        .accessibilityLabel(Text(verbatim: "Copy details, " + context))
                    Button("Delete…", role: .destructive) { confirmation = .delete(row) }
                        .accessibilityLabel(Text(verbatim: "Delete entry, " + context))
                        .disabled(activity.busy)
                }
                #if WIELD_TEST_HOOKS
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("ActivityContent")) } action: {
                    reportActions?($0)
                }
                #endif
                Text("macOS may share copied text via Universal Clipboard.").font(.caption).foregroundStyle(.primary)
            }
        }
        .padding(.vertical, 4)
    }

    private func toggle(_ row: ActivityRecord) {
        selection = row.id
        expanded = expanded == row.id ? nil : row.id
        feedback = ""
    }

    private func copy(_ row: ActivityRecord) {
        feedback = activity.copy(row, to: board ?? .general) ? "Details copied" : "Couldn’t copy details"
        announce(feedback)
    }

    private func announce(_ text: String) {
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }
}
