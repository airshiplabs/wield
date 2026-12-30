import AppKit
import ApplicationServices
import os
import WieldCore

// MARK: - Step reads and verified Accessibility writes

extension ElementReader {
    func readTarget(for step: ActionStep, in capture: ActCapture) async -> ActTarget? {
        await onQueue { self.stepTarget(step, in: capture) }
    }

    private func stepTarget(_ step: ActionStep, in capture: ActCapture) -> ActTarget? {
        dispatchPrecondition(condition: .onQueue(queue))
        let pid = capture.pid
        guard !capture.app.isTerminated else { return nil }
        let node: AXUIElement
        var scanned: StepTarget?
        switch step {
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .look: return nil
        case .replace:
            guard let edit = capture.edit else { return nil }
            node = edit.element.element
        case let .press(id), let .type(_, id?):
            guard capture.registered(id), let saved = capture.controls[id] else { return nil }
            node = saved.element.element
            scanned = saved.description
        case .key, .type(_, nil):
            guard focusedAppPID() == pid,
                  let focus = element(appElement(for: pid), kAXFocusedUIElementAttribute) else { return nil }
            node = focus
        case let .click(point), let .scroll(point, _), let .typeAt(_, point):
            guard point.x.isFinite, point.y.isFinite else { return nil }
            var hit: AXUIElement?
            let root: AXUIElement
            #if WIELD_TEST_HOOKS
            if let fixture = Headless.fixturePID {
                guard pid == fixture else { return nil }
                root = appElement(for: fixture)
            } else {
                root = AXUIElementCreateSystemWide()
            }
            #else
            root = AXUIElementCreateSystemWide()
            #endif
            AXUIElementSetMessagingTimeout(root, Self.messagingTimeout)
            guard AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &hit) == .success,
                  let hit else { return nil }
            node = hit
        }
        guard let app = allowedApp(for: node, pid: pid), app == capture.app else { return nil }
        var current = node
        for depth in 0...Self.editAncestorLimit {
            guard canReadText(current), let role = string(current, kAXRoleAttribute) else {
                return protectedTarget(current, kind: nil, app: app)
            }
            if let kind = Self.kind(ofRole: role) {
                let found = describeAction(current, kind: kind, app: app)
                if let scanned, !found.description.isSecure, found.description != scanned { return nil }
                return found
            }
            guard scanned == nil, depth < Self.editAncestorLimit,
                  role != kAXWindowRole, role != kAXApplicationRole,
                  let parent = element(current, kAXParentAttribute),
                  allowedApp(for: parent, pid: pid) != nil else { break }
            current = parent
        }
        guard scanned == nil else { return nil }
        return describeAction(node, kind: nil, app: app)
    }

    /// Compare AX identity on the queue as well as all the fields the user saw.
    fileprivate func matches(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) async -> Bool {
        await onQueue { self.unchanged(judged, step: step, in: capture) }
    }

    func unchanged(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) -> Bool {
        guard let fresh = stepTarget(step, in: capture), !fresh.description.isSecure,
              fresh.description == judged.description else { return false }
        return CFEqual(fresh.element.element, judged.element.element)
    }

    private func matchesAfterMove(_ judged: ActTarget, step: ActionStep, in capture: ActCapture) async -> Bool {
        await onQueue {
            guard let fresh = self.stepTarget(step, in: capture), !fresh.description.isSecure else { return false }
            let same = CFEqual(judged.element.element, fresh.element.element)
            return same && judged.description.matchesAfterPointerArrived(fresh.description, sameElement: same)
        }
    }

    /// An approved click can open a field. Bind the first such field for
    /// the rest of the text, even if another field appears at the same point.
    private func typingTarget(_ expected: ActTarget, at point: CGPoint, in capture: ActCapture) async -> ActTarget? {
        await onQueue {
            guard let fresh = self.stepTarget(.type(text: "", control: nil), in: capture),
                  !fresh.description.isSecure else { return nil }
            let same = CFEqual(expected.element.element, fresh.element.element)
            guard (same || !expected.description.takesText),
                  expected.description.typeAtMayType(into: fresh.description, sameElement: same, at: point)
            else { return nil }
            return fresh
        }
    }

    /// A queued closure is no longer in the Swift task. Forward cancellation
    /// explicitly and check it again immediately before every mutation.
    fileprivate func applyAX(_ step: ActionStep, to judged: ActTarget, in capture: ActCapture) async -> StepResult {
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        return await withTaskCancellationHandler {
            await onQueue {
                let node = judged.element.element
                let stopped = { cancelled.withLock { $0 } }
                guard Desktop.allowsLiveInput, !stopped(), self.unchanged(judged, step: step, in: capture),
                      self.copy(node, kAXEnabledAttribute) as? Bool == true else {
                    return .failed(reason: "The control changed or is unavailable.")
                }
                switch step {
                case .press:
                    guard self.canReadText(node), !stopped(),
                          AXUIElementPerformAction(node, kAXPressAction as CFString) == .success else {
                        return .failed(reason: "Wield could not press the control.")
                    }
                    return .done(via: .accessibility)
                case let .replace(text):
                    guard let edit = capture.edit, CFEqual(edit.element.element, node) else {
                        return .failed(reason: "The edit target changed.")
                    }
                    return self.write(text, in: node, edit: edit, stopped: stopped)
                case let .type(text, _):
                    return self.write(text, in: node, edit: nil, stopped: stopped)
                default: return .failed(reason: "This step does not use Accessibility.")
                }
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
    }

    func write(_ text: String, in node: AXUIElement, edit: EditTarget?, stopped: () -> Bool) -> StepResult {
        let changed = StepResult.failed(reason: "The field changed or cannot be edited.")
        guard isEditable(node), let before = fieldValue(node),
              let range = edit?.range ?? selectionRange(node, length: before.utf16.count),
              edit?.snapshot.isHeld(by: before) ?? true,
              Range(range, in: before) != nil else { return changed }

        // Choose one write path. An app can apply a successful write late, so
        // never follow an uncertain result with a second write.
        let attribute: String
        let replacement: String
        if isSettable(node, kAXSelectedTextAttribute) {
            if edit != nil {
                var desired = CFRange(location: range.location, length: range.length)
                guard let boxed = AXValueCreate(.cfRange, &desired), canReadText(node), !stopped(),
                      AXUIElementSetAttributeValue(node, kAXSelectedTextRangeAttribute as CFString, boxed) == .success
                else { return changed }
            }
            guard selectionRange(node, length: before.utf16.count) == range else { return changed }
            attribute = kAXSelectedTextAttribute
            replacement = text
        } else {
            guard isSettable(node, kAXValueAttribute) else { return changed }
            attribute = kAXValueAttribute
            replacement = (before as NSString).replacingCharacters(in: range, with: text)
        }
        guard let live = fieldValue(node), live.utf16.elementsEqual(before.utf16),
              canReadText(node), !stopped() else { return changed }
        guard AXUIElementSetAttributeValue(node, attribute as CFString, replacement as CFString) == .success,
              let after = fieldValue(node),
              WriteVerdict.compare(before: before, after: after, write: range, text: text) == .applied else {
            return .failed(reason: "Wield could not verify the edit. Check the field before trying again.")
        }
        return .done(via: .accessibility)
    }
}

extension ElementReader {
    /// The caller runs TaskLoop.judge and handles any required physical approval.
    /// Supply the exact step and target from that decision. A changed target
    /// stops the step, even if the new control has the same visible label.
    @MainActor
    func perform(
        _ step: ActionStep, in capture: ActCapture, judged: ActTarget,
        authorize: (ActionStep, StepTarget, StepTarget?) async -> Bool
    ) async -> StepResult {
        let stopped = StepResult.failed(reason: "The step stopped or the target changed.")
        guard Desktop.allowsLiveInput, !Task.isCancelled, !judged.description.isSecure else { return stopped }
        let fresh = await readTarget(for: step, in: capture)
        guard !Task.isCancelled, await authorize(step, judged.description, fresh?.description),
              fresh?.description == judged.description, !Task.isCancelled,
              await matches(judged, step: step, in: capture), !Task.isCancelled else { return stopped }

        do {
            switch step {
            case .openApp, .focusApp, .menu, .windowLayout, .annotate: return stopped
            case .press, .type, .replace:
                return await applyAX(step, to: judged, in: capture)
            case .look:
                return .failed(reason: "A look requires a new screenshot.")
            case let .key(key, modifiers):
                guard try await InputPoster.press(key, modifiers: modifiers, into: capture.pid) == nil else { return stopped }
                return .done(via: .keyboard)
            case let .click(point), let .scroll(point, _), let .typeAt(_, point):
                guard try await InputPoster.move(to: point) == nil else { return stopped }
                let reread = await Reread.untilMatch(
                    attempts: 3,
                    read: { await self.matchesAfterMove(judged, step: step, in: capture) },
                    matches: { $0 }, stops: { _ in false }, isCancelled: { Task.isCancelled },
                    pause: { try? await Task.sleep(for: .milliseconds(100)) }
                )
                guard case .matched = reread, !Task.isCancelled else { return stopped }
                if case let .scroll(_, lines) = step {
                    guard try await InputPoster.scroll(at: point, lines: lines) == nil else { return stopped }
                    return .done(via: .pointer)
                }
                guard try await InputPoster.click(at: point) == nil else { return stopped }
                guard case let .typeAt(text, _) = step else { return .done(via: .pointer) }
                var expected = judged
                let result = try await InputPoster.type(text, into: capture.pid) {
                    guard let field = await self.typingTarget(expected, at: point, in: capture) else { return false }
                    expected = field
                    return true
                }
                switch result.stop {
                case .cancelled, .wieldHasKeys: return .interrupted(typed: result.typed, of: text.count)
                case nil: return .done(via: .keyboard)
                }
            }
        } catch {
            return .failed(reason: error.reason)
        }
    }
}
