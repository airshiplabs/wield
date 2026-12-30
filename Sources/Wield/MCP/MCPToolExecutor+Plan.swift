import AppKit
import WieldCore

extension MCPToolExecutor {
    struct Plan {
        let step: ActionStep
        let mutation: ElementReader.Mutation?
        let control: Int?
    }

    func plan(_ call: MCPCall, view: MCPWindow) -> Plan? {
        let args = call.arguments
        var id = args["id"] as? Int
        if let label = args["label"] as? String {
            let matches = view.controls.filter { $0.label == label }
            guard matches.count == 1 else { return nil }
            id = matches[0].id
        }
        if let id, !view.capture.context.actions.canTarget(control: id) { return nil }
        switch call.tool {
        case .clickPoint:
            guard let x = args["x"] as? NSNumber, let y = args["y"] as? NSNumber else { return nil }
            // The right and bottom edges are exclusive in screen coordinates.
            let point = CGPoint(x: view.bounds.minX + min(x.doubleValue * view.bounds.width, view.bounds.width - 1),
                                y: view.bounds.minY + min(y.doubleValue * view.bounds.height, view.bounds.height - 1))
            return Plan(step: .click(at: point), mutation: nil, control: nil)
        case .click:
            guard let id else { return nil }
            return Plan(step: .press(control: id), mutation: .click, control: id)
        case .select:
            guard let id, let option = args["option"] as? String else { return nil }
            return Plan(step: .press(control: id), mutation: .select(option), control: id)
        case .type:
            guard let text = args["text"] as? String else { return nil }
            return Plan(step: .type(text: text, control: id),
                        mutation: .type(text, replace: args["replace"] as? Bool == true,
                                        submit: args["submit"] as? Bool == true), control: id)
        case .press:
            guard let raw = args["key"] as? String, let key = ActionKey(rawValue: raw == "enter" ? "return" : raw)
            else { return nil }
            let mods = (args["modifiers"] as? [String] ?? []).compactMap(ActionKey.Modifier.init(rawValue:))
            return Plan(step: .key(key, modifiers: Set(mods)), mutation: nil, control: nil)
        case .scroll:
            guard let lines = args["lines"] as? Int else { return nil }
            let point = CGPoint(x: (args["x"] as? Int).map { CGFloat($0) } ?? view.bounds.midX,
                                y: (args["y"] as? Int).map { CGFloat($0) } ?? view.bounds.midY)
            guard view.bounds.contains(point) else { return nil }
            return Plan(step: .scroll(at: point, lines: args["direction"] as? String == "up" ? -lines : lines),
                        mutation: nil, control: nil)
        default: return nil
        }
    }
}
