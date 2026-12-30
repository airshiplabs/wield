import Foundation

/// Reads the one `<wield_actions>` block that a model reply may end with.
public enum ActionReply {
    static let openTag = "<wield_actions>"
    static let openTagStart = "<wield_actions"
    static let closeTag = "</wield_actions>"
    private static let fence = "```"
    private static let stepTextLimit = 10_000
    private static let typedTextLimit = 1_000
    private static let stepLimit = 10
    private static let noContextReason = "you did not point at anything. Point at the element first"

    /// Hide action blocks, their fence lines and any unfinished block from the bubble.
    public static func visibleText(_ reply: String) -> String {
        var visible = ""
        var rest = reply[...]
        while let open = rest.range(of: openTag) {
            visible += withoutTrailingFence(rest[..<open.lowerBound])
            guard let close = rest[open.upperBound...].range(of: closeTag) else { return visible }
            rest = withoutLeadingFence(rest[close.upperBound...])
        }
        return visible + rest
    }

    /// True when the bubble would show more than white space. A reply of steps alone draws
    /// its step card and no bubble.
    public static func hasVisibleText(_ reply: String) -> Bool {
        !visibleText(reply).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// No list or an empty list finishes the task. Coordinate steps use the request's screenshot.
    public static func plan(in reply: String, scope: ActionScope?, picture: ScreenPicture?, origin: TaskOrigin = .pointed) throws -> ActionPlan {
        guard let body = try blockBody(in: reply) else { return finished }
        var entries = try decode(body)
        if origin == .voiceWholeScreen {
            return try voicePlan(entries, picture: picture)
        }
        guard !entries.isEmpty else { return finished }
        // A final done finishes the task, so a lone done parses under every scope.
        if let last = entries.indices.last, let index = entries.firstIndex(where: { $0["action"] as? String == "look" }),
           index != last {
            throw ActionReplyError.malformed("look must be the last step")
        }
        let finishesTask = entries.last?["action"] as? String == "done"
        if finishesTask { entries.removeLast() }
        guard !entries.contains(where: { $0["action"] as? String == "done" }) else {
            throw ActionReplyError.malformed("done must be the last step")
        }
        guard !entries.isEmpty else { return finished }
        guard let scope else { throw ActionReplyError.cannotAct(reason: noContextReason) }
        guard entries.count <= stepLimit else { throw ActionReplyError.tooManySteps }
        // A dragged region has no element, so only coordinate steps and look can run there.
        let element: (text: EditableText, controls: [PointControl], listCut: Bool)? =
            if case let .element(text, controls, listCut) = scope { (text, controls, listCut) } else { nil }

        var steps: [ActionStep] = []
        var marked: Set<Int> = []
        for (index, entry) in entries.enumerated() {
            let number = index + 1
            guard let action = entry["action"] as? String else {
                throw ActionReplyError.malformed("step \(number) has no action")
            }
            if try isMarked(entry, step: number) { marked.insert(index) }
            let isCoordinateType = action == "type" && (entry["x"] != nil || entry["y"] != nil)
            if case let .unavailable(reason) = scope, ["replace", "press", "type"].contains(action), !isCoordinateType {
                throw ActionReplyError.elementStepUnavailable(reason: reason)
            }
            // Under a region the element steps threw above, so they never read these values.
            let (text, controls, listCut) = element ?? (.readOnly, [], false)
            switch action {
            case "replace":
                let newText = try stepText(of: entry, step: number).trimmingCharacters(in: .whitespacesAndNewlines)
                switch text {
                case .readOnly: throw ActionReplyError.notEditable
                case .tooLong: throw ActionReplyError.tooLong
                case .replaceable: break
                }
                guard !steps.contains(where: \.writesText) else { throw ActionReplyError.lateReplace(step: number) }
                steps.append(.replace(text: newText))
            case "press":
                let id = try controlID(of: entry, step: number)
                try checkTarget(id, in: scope, controls: controls, listCut: listCut)
                steps.append(.press(control: id))
            case "type" where entry["x"] != nil || entry["y"] != nil:
                guard entry["control"] == nil else {
                    throw ActionReplyError.malformed("step \(number) has both a control and x and y")
                }
                let typed = try stepText(of: entry, step: number)
                guard !typed.isEmpty else { throw ActionReplyError.missingText(step: number) }
                guard typed.count <= typedTextLimit else { throw ActionReplyError.typedTextTooLong(step: number) }
                steps.append(.typeAt(text: typed, at: try point(of: entry, step: number, in: picture)))
            case "type":
                let typed = try stepText(of: entry, step: number)
                guard !typed.isEmpty else { throw ActionReplyError.missingText(step: number) }
                let id = entry["control"] == nil ? nil : try controlID(of: entry, step: number)
                if let id {
                    guard let control = controls.first(where: { $0.id == id }) else {
                        throw ActionReplyError.unknownControl(id)
                    }
                    guard control.kind.takesText else { throw ActionReplyError.takesNoText(control: id) }
                    try checkTarget(id, in: scope, controls: controls, listCut: listCut)
                }
                steps.append(.type(text: typed, control: id))
            case "click":
                steps.append(.click(at: try point(of: entry, step: number, in: picture)))
            case "look":
                guard picture != nil else { throw ActionReplyError.noPicture }
                steps.append(.look)
            case "key":
                // A key goes wherever the keyboard is, so it needs the screenshot that shows it.
                guard picture != nil else { throw ActionReplyError.noPicture }
                steps.append(try key(of: entry, step: number))
            case "scroll":
                steps.append(try scroll(of: entry, step: number, in: picture))
            default:
                throw ActionReplyError.unknownAction(action)
            }
        }
        return ActionPlan(steps: steps, markedByModel: marked, finishesTask: finishesTask)
    }

    /// True when the reply holds a block, readable or not, that is more than an empty list or
    /// a lone done.
    static func proposesSteps(_ reply: String) -> Bool {
        guard reply.contains(openTagStart) else { return false }
        guard let body = try? blockBody(in: reply), let entries = try? decode(body) else { return true }
        return entries.contains { $0["action"] as? String != "done" }
    }

    private static let finished = ActionPlan(steps: [], markedByModel: [], finishesTask: true)
    private static let scrollLines = 1...25

    private static func key(of entry: [String: Any], step: Int) throws -> ActionStep {
        guard let name = entry["key"] as? String else { throw ActionReplyError.malformed("step \(step) has no key") }
        guard let key = ActionKey(rawValue: name) else { throw ActionReplyError.unknownKey(name) }
        let names = entry["modifiers"] ?? [String]()
        guard let list = names as? [String] else {
            throw ActionReplyError.malformed("step \(step) has modifiers that are not a list of names")
        }
        let modifiers = try list.map { name in
            guard let modifier = ActionKey.Modifier(rawValue: name) else {
                throw ActionReplyError.malformed("step \(step) has the unknown modifier \"\(name)\"")
            }
            return modifier
        }
        return .key(key, modifiers: Set(modifiers))
    }

    private static func scroll(of entry: [String: Any], step: Int, in picture: ScreenPicture?) throws -> ActionStep {
        let sign: Int
        switch entry["direction"] as? String {
        case "up": sign = -1
        case "down": sign = 1
        default: throw ActionReplyError.malformed("step \(step) needs a direction of up or down")
        }
        guard let amount = number(entry["amount"]).flatMap({ Int(exactly: $0) }), scrollLines.contains(amount) else {
            throw ActionReplyError.malformed("step \(step) needs a whole amount from 1 to 25 lines")
        }
        return .scroll(at: try point(of: entry, step: step, in: picture), lines: sign * amount)
    }

    private static func isMarked(_ entry: [String: Any], step: Int) throws -> Bool {
        guard let value = entry["consequential"] else { return false }
        guard isBoolean(value), let marked = value as? Bool else {
            throw ActionReplyError.malformed("step \(step) has a consequential that is not true or false")
        }
        return marked
    }

    /// Maps the step's `x` and `y`, pixels of the request's screenshot, to a screen point.
    private static func point(of entry: [String: Any], step: Int, in picture: ScreenPicture?) throws -> CGPoint {
        guard let picture else { throw ActionReplyError.noPicture }
        guard let x = number(entry["x"]), let y = number(entry["y"]) else {
            throw ActionReplyError.malformed("step \(step) needs numbers for x and y")
        }
        guard let point = picture.screenPoint(x: x, y: y) else { throw ActionReplyError.outsidePicture(step: step) }
        return point
    }

    // JSONSerialization reads true and false as NSNumber, so `as? Double` alone takes a Boolean
    // for 1 or 0.
    private static func number(_ value: Any?) -> Double? {
        guard let value, !isBoolean(value), let number = value as? NSNumber else { return nil }
        return number.doubleValue
    }

    private static func isBoolean(_ value: Any) -> Bool {
        CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID()
    }

    private static func stepText(of entry: [String: Any], step: Int) throws -> String {
        guard let text = entry["text"] as? String else { throw ActionReplyError.malformed("step \(step) has no text") }
        guard text.count <= stepTextLimit else { throw ActionReplyError.textTooLong(step: step) }
        return text
    }

    private static func controlID(of entry: [String: Any], step: Int) throws -> Int {
        guard let raw = entry["control"], !isBoolean(raw), let id = raw as? Int else {
            throw ActionReplyError.malformed("step \(step) has no control number")
        }
        return id
    }

    private static func checkTarget(_ id: Int, in scope: ActionScope, controls: [PointControl], listCut: Bool) throws {
        guard let control = controls.first(where: { $0.id == id }) else { throw ActionReplyError.unknownControl(id) }
        guard !scope.canTarget(control: id) else { return }
        if listCut { throw ActionReplyError.controlListCut }
        guard let label = control.label else { throw ActionReplyError.unlabeledControl }
        throw ActionReplyError.ambiguousControl(label: label)
    }

    private static func blockBody(in reply: String) throws -> Substring? {
        guard let open = reply.range(of: openTag) else { return nil }
        let rest = reply[open.upperBound...]
        guard !rest.contains(openTag) else { throw ActionReplyError.moreThanOneList }
        guard let close = rest.range(of: closeTag) else { throw ActionReplyError.unfinished }
        guard withoutLeadingFence(rest[close.upperBound...]).allSatisfy(\.isWhitespace) else {
            throw ActionReplyError.malformed("the action list must end the reply")
        }
        return rest[..<close.lowerBound]
    }

    private static func decode(_ body: Substring) throws -> [[String: Any]] {
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: Data(body.utf8))
        } catch {
            throw ActionReplyError.malformed("the list is not valid JSON")
        }
        guard let list = parsed as? [Any] else { throw ActionReplyError.malformed("the block does not hold a list") }
        return try list.enumerated().map { index, item in
            guard let entry = item as? [String: Any] else {
                throw ActionReplyError.malformed("step \(index + 1) is not an object")
            }
            return entry
        }
    }

    private static func withoutTrailingFence(_ text: Substring) -> Substring {
        let end = text.lastIndex { !$0.isWhitespace }.map { text.index(after: $0) } ?? text.startIndex
        let kept = text[..<end]
        let lineStart = kept.lastIndex(where: \.isNewline).map { kept.index(after: $0) } ?? kept.startIndex
        guard kept[lineStart...].trimmingCharacters(in: .whitespaces).hasPrefix(fence) else { return text }
        return kept[..<lineStart]
    }

    private static func withoutLeadingFence(_ text: Substring) -> Substring {
        let line = text.drop(while: \.isWhitespace)
        guard line.hasPrefix(fence), text[..<line.startIndex].contains(where: \.isNewline) else { return text }
        let tail = line.dropFirst(fence.count).drop { $0.isWhitespace && !$0.isNewline }
        return tail.first?.isNewline == false ? text : tail
    }
}

extension ActionReply {
    /// A voice turn proposes one effect on this capture. A second effect requires a new turn.
    private static func voicePlan(_ entries: [[String: Any]], picture: ScreenPicture?) throws -> ActionPlan {
        guard !entries.isEmpty else { return finished }
        let invalid = ActionReplyError.malformed("Invalid voice action")
        guard entries.count <= 2, let entry = entries.first, let name = entry["action"] as? String,
              entries.count == 1 || (entries.last as? [String: String]) == ["action": "done"] else { throw invalid }
        func check(_ fields: Set<String>) throws {
            guard Set(entry.keys).isSubset(of: fields.union(["action", "consequential"])) else { throw invalid }
        }
        let marked = try isMarked(entry, step: 1)
        let step: ActionStep
        switch name {
        case "done":
            guard entries.count == 1, entry.count == 1 else { throw invalid }
            return finished
        case "openApp", "focusApp":
            try check(["bundleID", "name"])
            guard let id = entry["bundleID"] as? String, let app = entry["name"] as? String,
                  validName(app), validID(id), !SensitiveApps.contains(bundleIdentifier: id, name: app) else { throw invalid }
            step = name == "openApp" ? .openApp(bundleID: id, name: app) : .focusApp(bundleID: id, name: app)
        case "menu":
            try check(["path", "appBundleID"])
            guard let path = entry["path"] as? [String], (2...16).contains(path.count), path.allSatisfy(validName),
                  let id = entry["appBundleID"] as? String, validID(id),
                  !SensitiveApps.contains(bundleIdentifier: id, name: "") else { throw invalid }
            step = .menu(path: path, appBundleID: id)
        case "windowLayout":
            try check(["layout"])
            guard let value = entry["layout"] as? String, let layout = WindowLayoutIntent(rawValue: value) else { throw invalid }
            step = .windowLayout(layout)
        case "annotate":
            try check(["plan"])
            guard let plan = entry["plan"] as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: plan),
                  let marks = AnnotationPlan.parse(String(decoding: data, as: UTF8.self)) else { throw invalid }
            step = .annotate(marks)
        case "hotkey", "key":
            try check(["key", "modifiers"])
            guard picture?.coverage == .window else { throw ActionReplyError.noPicture }
            step = try key(of: entry, step: 1)
        case "scroll":
            try check(["direction", "amount", "x", "y"])
            guard picture?.coverage == .window else { throw ActionReplyError.noPicture }
            step = try scroll(of: entry, step: 1, in: picture)
        default: throw ActionReplyError.unknownAction(name)
        }
        return ActionPlan(steps: [step], markedByModel: marked ? [0] : [], finishesTask: entries.count == 2)
    }

    static func validName(_ value: String) -> Bool {
        (1...256).contains(value.utf8.count) && !value.allSatisfy(\.isWhitespace) &&
            value.unicodeScalars.allSatisfy { ![.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) }
    }

    static func validID(_ id: String) -> Bool {
        (1...255).contains(id.utf8.count) && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }
    }
}
