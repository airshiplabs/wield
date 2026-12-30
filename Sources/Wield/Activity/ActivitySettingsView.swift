import SwiftUI
import WieldCore

enum ActivityConfirmation: Identifiable {
    case clear, disable, delete(ActivityRecord), shorten(ActivityRetention)
    var id: String { title }
    var title: String {
        switch self {
        case .clear: "Clear all activity history?"
        case .disable: "Turn off activity history and delete all entries?"
        case .delete: "Delete this entry?"
        case .shorten(let days): "Delete entries older than \(days.rawValue) days?"
        }
    }

    var explanation: String {
        switch self {
        case .clear: "This deletes every Activity entry on this Mac, including filtered entries. Recording stays on. The separate agent security log is unchanged."
        case .disable: "Recording will stop and all Activity entries on this Mac will be deleted. The separate agent security log is unchanged."
        case .delete(let row): "\(row.surface.title) · \(row.actionKind.title) · \(row.timestamp.formatted())"
        case .shorten: "Older entries will be deleted from this Mac."
        }
    }

    var action: String {
        switch self {
        case .clear: "Clear History"
        case .disable: "Turn Off and Delete"
        case .delete: "Delete"
        case .shorten(let days): "Keep \(days.rawValue) Days"
        }
    }

    @MainActor func apply(to activity: ActivityController) {
        switch self {
        case .clear: activity.clearAll()
        case .disable: activity.disableAndDelete()
        case .delete(let row): activity.delete(row.id)
        case .shorten(let days): activity.changeRetention(days)
        }
    }
}

struct ActivitySheet: View {
    let intent: ActivityConfirmation
    let activity: ActivityController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: intent.title).font(.headline)
            Text(verbatim: intent.explanation + " This can’t be undone.").fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .onExitCommand { dismiss() }
                Button(role: .destructive) {
                    guard !activity.busy else { return }
                    intent.apply(to: activity)
                    dismiss()
                } label: { Text(verbatim: intent.action) }
                .disabled(activity.busy)
            }
        }
        .padding(24)
        .frame(width: 390)
        .onExitCommand { dismiss() }
    }
}

extension ActivityController {
    var explanation: String {
        "Keep a record of actions and results from Point, Voice, and Agents on this Mac for up to \(retention.rawValue) days. Wield skips sensitive apps and saves no questions, answers, typed text, audio, or screenshots in Activity."
    }
}

struct ActivityProblem: View {
    let activity: ActivityController
    var body: some View {
        if activity.pendingPurge {
            if activity.busy {
                ProgressView("Deleting activity…")
            } else {
                Text("Recording is off. Some history may remain on this Mac.")
                Button("Retry Deletion") { activity.disableAndDelete() }
            }
        } else if activity.loadFailed {
            Text("Couldn’t load activity")
            Button("Retry") { activity.reload() }.disabled(activity.busy)
        } else if let notice = activity.notice {
            Text(verbatim: notice)
        }
    }
}

struct ActivitySettingsView: View {
    let activity: ActivityController
    @State var confirmation: ActivityConfirmation?

    var body: some View {
        Form {
            Section {
                Toggle("Save activity on this Mac", isOn: Binding(get: { activity.enabled }, set: { on in
                    if on { activity.enable() }
                    else if activity.records.isEmpty && !activity.loadFailed { activity.disableAndDelete() }
                    else { confirmation = .disable }
                }))
                .toggleStyle(.switch)
            } footer: {
                Text(verbatim: activity.explanation + " The separate agent security log stays on.")
                    .settingsFooter
            }
            .disabled(activity.updating || activity.pendingPurge)
            Section {
                Picker("Keep for", selection: Binding(get: { activity.retention }, set: { value in
                    if value.rawValue < activity.retention.rawValue && activity.affected(by: value) > 0 {
                        confirmation = .shorten(value)
                    } else { activity.changeRetention(value) }
                })) {
                    ForEach(ActivityRetention.allCases, id: \.self) { value in
                        Text(verbatim: "\(value.rawValue) days").tag(value)
                    }
                }
                .disabled(activity.loadFailed)
                Button("Clear History…", role: .destructive) { confirmation = .clear }
                    .disabled(!activity.enabled || (activity.records.isEmpty && !activity.loadFailed))
            } footer: {
                Text("Older entries may be removed sooner when storage is full.").settingsFooter
            }
            .disabled(activity.updating || activity.pendingPurge)
            if activity.pendingPurge || activity.loadFailed || activity.notice != nil {
                Section { ActivityProblem(activity: activity) }
            }
        }
        .formStyle(.grouped)
        .onAppear { activity.opened() }
        .onDisappear { activity.closed() }
        .sheet(item: $confirmation) { ActivitySheet(intent: $0, activity: activity) }
        .environment(\.openURL, OpenURLAction { _ in .discarded })
    }
}
