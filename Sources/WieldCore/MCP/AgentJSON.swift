import Foundation

/// Locate the opening brace without serializing unrelated keys or numbers.
struct AgentJSON {
    private let text: String
    private let serverNames: Set<String>
    private var index: String.UTF8View.Index
    private var tokens: [(UInt8, String.Index, String.Index)] = []

    init(_ text: String) throws {
        guard let root = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else {
            throw AgentConfigPatcher.Failure.unsupported
        }
        self.text = text
        serverNames = Set((root["mcpServers"] as? [String: Any] ?? [:]).keys)
        index = text.utf8.startIndex
        // A combining mark can share a Character with the opening quote.
        while index < text.utf8.endIndex {
            let start = index
            let first = advance()
            switch first {
            case 0x20, 0x09, 0x0A, 0x0D: continue
            case UInt8(ascii: "\""):
                while index < text.utf8.endIndex {
                    let next = advance()
                    if next == UInt8(ascii: "\"") { break }
                    if next == UInt8(ascii: "\\"), index < text.utf8.endIndex { _ = advance() }
                }
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if tokens.last?.0 == UInt8(ascii: ",") { throw AgentConfigPatcher.Failure.unsupported }
            default: break
            }
            tokens.append((first, start, index))
        }
        guard tokens.first?.0 == UInt8(ascii: "{") else { throw AgentConfigPatcher.Failure.unsupported }
    }

    private mutating func advance() -> UInt8 {
        defer { text.utf8.formIndex(after: &index) }
        return text.utf8[index]
    }

    private func member(_ name: String, in object: Int) throws -> Int? {
        var depth = 0
        var found: Int?
        for offset in (object + 1)..<tokens.count {
            let (symbol, start, end) = tokens[offset]
            if symbol == UInt8(ascii: "}") && depth == 0 { break }
            if symbol == UInt8(ascii: "{") || symbol == UInt8(ascii: "[") { depth += 1 }
            if symbol == UInt8(ascii: "}") || symbol == UInt8(ascii: "]") { depth -= 1 }
            guard depth == 0, symbol == UInt8(ascii: "\""), offset + 2 < tokens.count,
                  tokens[offset + 1].0 == UInt8(ascii: ":") else { continue }
            let key = try JSONDecoder().decode(String.self, from: Data(text.utf8[start..<end]))
            if key == name {
                guard found == nil else { throw AgentConfigPatcher.Failure.unsupported }
                found = offset + 2
            }
        }
        return found
    }

    func adding(_ entry: String) throws -> String {
        let servers = try member("mcpServers", in: 0)
        let target = servers ?? 0
        guard tokens[target].0 == UInt8(ascii: "{"), target + 1 < tokens.count,
              !serverNames.contains("wield"), try servers == nil || member("wield", in: target) == nil else {
            throw AgentConfigPatcher.Failure.unsupported
        }
        let fragment = servers == nil ? "\"mcpServers\":{\(entry)}" : " " + entry
        var result = text
        let comma = tokens[target + 1].0 == UInt8(ascii: "}") ? "" : ","
        result.insert(contentsOf: fragment + comma, at: tokens[target].2)
        guard let root = try JSONSerialization.jsonObject(with: Data(result.utf8)) as? [String: Any],
              let patched = root["mcpServers"] as? [String: Any],
              Set(patched.keys) == serverNames.union(["wield"]) else {
            throw AgentConfigPatcher.Failure.unsupported
        }
        return result
    }
}
