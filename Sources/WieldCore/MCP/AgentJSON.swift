import Foundation

/// Locate the opening brace without serializing unrelated keys or numbers.
struct AgentJSON {
    private let text: String
    private var index: String.Index
    private var tokens: [(Character, String.Index, String.Index)] = []

    init(_ text: String) throws {
        self.text = text
        index = text.startIndex
        while index < text.endIndex {
            let start = index
            let first = advance()
            if first == "\"" {
                while index < text.endIndex {
                    let next = advance()
                    if next == "\"" { break }
                    if next == "\\", index < text.endIndex { _ = advance() }
                }
            }
            if !first.isWhitespace {
                if first == "}" || first == "]", tokens.last?.0 == "," {
                    throw AgentConfigPatcher.Failure.unsupported
                }
                tokens.append((first, start, index))
            }
        }
        guard try JSONSerialization.jsonObject(with: Data(text.utf8)) is [String: Any],
              tokens.first?.0 == "{" else { throw AgentConfigPatcher.Failure.unsupported }
    }

    private mutating func advance() -> Character {
        defer { text.formIndex(after: &index) }
        return text[index]
    }

    private func member(_ name: String, in object: Int) throws -> Int? {
        var depth = 0
        var found: Int?
        for offset in (object + 1)..<tokens.count {
            let (symbol, start, end) = tokens[offset]
            if symbol == "}" && depth == 0 { break }
            if symbol == "{" || symbol == "[" { depth += 1 }
            if symbol == "}" || symbol == "]" { depth -= 1 }
            guard depth == 0, symbol == "\"", offset + 2 < tokens.count, tokens[offset + 1].0 == ":" else { continue }
            let key = try JSONDecoder().decode(String.self, from: Data(text[start..<end].utf8))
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
        guard tokens[target].0 == "{", target + 1 < tokens.count,
              try servers == nil || member("wield", in: target) == nil else {
            throw AgentConfigPatcher.Failure.unsupported
        }
        let fragment = servers == nil ? "\"mcpServers\":{\(entry)}" : " " + entry
        var result = text
        let comma = tokens[target + 1].0 == "}" ? "" : ","
        result.insert(contentsOf: fragment + comma, at: text.index(after: tokens[target].1))
        return result
    }
}
