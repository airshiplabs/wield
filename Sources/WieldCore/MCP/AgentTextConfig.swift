import Foundation

/// WieldCore has no YAML or TOML dependency. Accept a narrow grammar only.
/// Leave multiline, ambiguous and richer configurations for manual setup.
enum AgentTextConfig {
    private static let unsupported = AgentConfigPatcher.Failure.unsupported

    private static func lines(_ text: String) throws -> [String] {
        guard text.unicodeScalars.allSatisfy({ $0 == "\n" || ($0.value >= 32 && $0.value != 127) }) else {
            throw unsupported
        }
        return text.components(separatedBy: "\n")
    }

    private static func key(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count < 256 &&
            value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "_-".contains($0)) }
    }

    private static func scalar(_ value: String) -> Bool {
        if value == "true" || value == "false" || Int64(value).map(String.init) == value { return true }
        let bytes = value.utf8
        guard bytes.count >= 2 else { return false }
        if bytes.first == 0x22 && bytes.last == 0x22 {
            return !bytes.contains("\\/".utf8) && !bytes.contains("\\u".utf8)
                && (try? JSONDecoder().decode(String.self, from: Data(bytes))) != nil
        }
        return bytes.first == 0x27 && bytes.last == 0x27 && !bytes.dropFirst().dropLast().contains(0x27)
    }

    private static func array(_ value: String) -> Bool {
        guard value.first == "[", value.last == "]" else { return false }
        let body = value.dropFirst().dropLast()
        return body.isEmpty || body.components(separatedBy: ",").allSatisfy { scalar($0.trimmingCharacters(in: .whitespaces)) }
    }

    @discardableResult private static func assignment(_ text: String, keys: inout Set<String>, inline: Bool) throws -> String {
        guard let equal = text.firstIndex(of: "=") else { throw unsupported }
        let name = text[..<equal].trimmingCharacters(in: .whitespaces)
        let value = text[text.index(after: equal)...].trimmingCharacters(in: .whitespaces)
        guard key(name), keys.insert(name).inserted else { throw unsupported }
        if scalar(value) || array(value) { return name }
        guard !inline, value.first == "{", value.last == "}" else { throw unsupported }
        var fields = Set<String>()
        let body = value.dropFirst().dropLast().trimmingCharacters(in: .whitespaces)
        if !body.isEmpty {
            for field in body.components(separatedBy: ",") { try assignment(field, keys: &fields, inline: true) }
        }
        return name
    }

    static func codex(_ text: String, entry: String) throws -> String {
        var tables = Set<String>()
        var values = Set<String>()
        var keys = Set<String>()
        var table = ""
        for raw in try lines(text) {
            let line = raw.prefix { $0 != "#" }.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.first == "[", line.last == "]" {
                table = String(line.dropFirst().dropLast())
                let parts = table.components(separatedBy: ".")
                guard parts.allSatisfy(key), tables.insert(table).inserted,
                      parts.count <= 2, !values.contains(parts[0]), !values.contains(table),
                      table != "mcp_servers.wield" else { throw unsupported }
                keys = []
            } else {
                let name = try assignment(line, keys: &keys, inline: false)
                let fullName = table.isEmpty ? name : table + "." + name
                guard fullName != "mcp_servers", fullName != "mcp_servers.wield",
                      !tables.contains(fullName), values.insert(fullName).inserted else { throw unsupported }
            }
        }
        return text + "\n" + entry + "\n"
    }

    static let newExtensions = "extensions:\n  # Added by Wield\n"

    static func goose(_ text: String, entry: String) throws -> String {
        var path: [String] = []
        var seen = Set<[String]>()
        var rows = try lines(text)
        var extensions: Int?
        for (index, raw) in rows.enumerated() {
            let indent = raw.prefix { $0 == " " }.count
            let line = raw.dropFirst(indent).prefix { $0 != "#" }
            if line.isEmpty { continue }
            guard let colon = line.firstIndex(of: ":"), indent % 2 == 0, indent / 2 <= min(path.count, 8) else {
                throw unsupported
            }
            let name = String(line[..<colon])
            let tail = line[line.index(after: colon)...]
            let value = tail.trimmingCharacters(in: .whitespaces)
            path = Array(path.prefix(indent / 2))
            let field = path + [name]
            guard key(name), seen.insert(field).inserted, tail.isEmpty || tail.first == " ",
                  field != ["extensions", "wield"] else { throw unsupported }
            if field == ["extensions"] {
                guard value.isEmpty else { throw unsupported }
                extensions = index
            }
            if value.isEmpty { path = field }
            else if !scalar(value) && !array(value) && value != "{}" {
                guard value.first?.isLetter == true,
                      value.allSatisfy({ $0.isLetter || $0.isNumber || " ._/-".contains($0) }) else { throw unsupported }
            }
        }
        guard let extensions else { return newExtensions + entry + "\n" + text }
        rows.insert(entry, at: extensions + 1)
        return rows.joined(separator: "\n")
    }
}
