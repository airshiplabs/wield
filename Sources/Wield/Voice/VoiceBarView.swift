import SwiftUI
import WieldCore

struct VoiceBarView: View {
    let bar: VoiceBar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if WIELD_TEST_HOOKS
    var simulateReducedMotion: Bool?
    var reportMeterFrame: ((CGRect) -> Void)?
    private var staticMeter: Bool { simulateReducedMotion ?? reduceMotion }
    #else
    private var staticMeter: Bool { reduceMotion }
    #endif
    @FocusState private var focus: Control?
    private enum Control { case cancel, stop }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(bar.mic.rawValue, systemImage: bar.mic == .off ? "mic.slash" : "mic.fill")
                    .fontWeight(.semibold)
                if bar.mic == .listening && !staticMeter {
                    Capsule()
                        .fill(Color(.sRGB, white: 0.45, opacity: 1))
                        .frame(width: 40, height: 6)
                        .overlay(alignment: .leading) {
                            Capsule().fill(scheme == .dark ? Color.white : .black)
                                .frame(width: 40 * CGFloat(bar.level))
                        }
                        .accessibilityHidden(true)
                        #if WIELD_TEST_HOOKS
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { reportMeterFrame?($0) }
                        #endif
                }
                Spacer()
                Picker("Mode", selection: Binding(get: { bar.session.mode }, set: { bar.switchMode($0) })) {
                    Text(bar.session.mode == .guide ? "✓ Guide" : "Guide").tag(VoiceControlMode.guide).help("Just show me. You control the app.")
                    Text(bar.session.mode == .act ? "✓ Act" : "Act").tag(VoiceControlMode.act).help("Preview each change.")
                }
                .labelsHidden().pickerStyle(.segmented).frame(width: 148)
                .disabled(bar.session.phase == .acting)
            }
            .frame(height: 32)
            if let preview = bar.preview, let id = bar.session.pendingApproval {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: "“\(bar.transcript)”").foregroundStyle(.secondary)
                        Text(verbatim: "Voice · " + VoiceSpeaker.spokenText(preview.app)).bold()
                        Text(verbatim: preview.change).fixedSize(horizontal: false, vertical: true)
                        Text("Physical click required.").font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack {
                    Button("Cancel", action: { bar.stop() }).focused($focus, equals: .cancel)
                    ApprovalControl(bar: bar, id: id, effect: preview.effect).id(id).fixedSize()
                }.controlSize(.large)
            } else if bar.reviewing && bar.mic == .off {
                ScrollView {
                    Text(verbatim: bodyLine)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(verbatim: bodyLine)
                    .truncationMode(bar.mic == .listening ? .head : .tail)
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            ViewThatFits(in: .horizontal) {
                HStack { progress; Spacer(); controls }
                VStack { progress; HStack { controls } }
            }
            .controlSize(.large)
        }
        .padding(12)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .transaction { $0.disablesAnimations = true }

        .onChange(of: bar.reviewing) { focus = bar.reviewing ? (bar.preview == nil ? .stop : .cancel) : nil }
        .onChange(of: bar.session.pendingApproval) { if bar.reviewing && bar.preview != nil { focus = .cancel } }
    }

    private var bodyLine: String {
        if !bar.instruction.isEmpty { return bar.instruction }
        if !bar.transcript.isEmpty { return "“\(bar.transcript)”" }
        return bar.mic == .listening ? "Listening…" : "Ready"
    }

    private var progress: some View {
        Text(bar.step).monospacedDigit().font(.callout).lineLimit(1)
    }

    @ViewBuilder private var controls: some View {
        if bar.reviewing { Button("Return to app", action: { bar.returnToApp() }) }
        if bar.undoPreview != nil { Button("Undo", action: { bar.reviewUndo() }).help("Preview undo") }
        Button("Pause", action: { bar.pause() }).disabled(bar.session.phase == .paused)
        Button("Stop", action: { bar.stop() }).focused($focus, equals: .stop)
    }
}

/// No target/action or key equivalent. Only the current button's down event can reach the gate.
private struct ApprovalControl: NSViewRepresentable {
    let bar: VoiceBar
    let id: VoiceSessionState.ApprovalID
    let effect: VoiceBar.Preview.Effect

    final class Button: NSButton {
        var onDown: ((NSEvent, TimeInterval) -> Void)?
        private var shown = TimeInterval.infinity
        override var acceptsFirstResponder: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            if shown == .infinity { shown = ProcessInfo.processInfo.systemUptime }
        }
        override func mouseDown(with event: NSEvent) {
            guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            onDown?(event, shown)
        }
    }

    func makeNSView(context: Context) -> Button {
        let button = Button(title: "Approve " + effect.rawValue, target: nil, action: nil)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.setAccessibilityHelp("Physical click required.")
        button.onDown = { [weak bar, id] event, shown in bar?.approve(id, event: event, shown: shown) }
        return button
    }

    func updateNSView(_ nsView: Button, context: Context) {}
}
