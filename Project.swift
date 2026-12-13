import Foundation

/// How a placeholder in `Project.commandTemplate` was resolved by the user.
enum PlaceholderPick: Equatable, Hashable {
    case envKey(String)    // user picked an env key from the project — we look up its value at render time
    case manual(String)    // user typed a literal value (persisted)
}

extension PlaceholderPick: Codable {
    private enum CodingKeys: String, CodingKey { case kind, value }
    private enum Kind: String { case envKey, manual }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .envKey(let key):
            try c.encode(Kind.envKey.rawValue, forKey: .kind)
            try c.encode(key, forKey: .value)
        case .manual(let val):
            try c.encode(Kind.manual.rawValue, forKey: .kind)
            try c.encode(val, forKey: .value)
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kindRaw = try c.decode(String.self, forKey: .kind)
        let value = try c.decode(String.self, forKey: .value)
        switch Kind(rawValue: kindRaw) {
        case .envKey: self = .envKey(value)
        case .manual: self = .manual(value)
        case .none:
            throw DecodingError.dataCorruptedError(
                forKey: .kind, in: c,
                debugDescription: "Unknown PlaceholderPick kind: \(kindRaw)"
            )
        }
    }
}

struct Project: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String
    var content: String = ""
    var commandTemplate: String = ""
    var commandPicks: [String: PlaceholderPick] = [:]
    var logText: String = ""
    var logFilter: String = ""
    var logMatchMode: LogMatchMode = .any
    var logCaseSensitive: Bool = false
    var updatedAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        content: String = "",
        commandTemplate: String = "",
        commandPicks: [String: PlaceholderPick] = [:],
        logText: String = "",
        logFilter: String = "",
        logMatchMode: LogMatchMode = .any,
        logCaseSensitive: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.content = content
        self.commandTemplate = commandTemplate
        self.commandPicks = commandPicks
        self.logText = logText
        self.logFilter = logFilter
        self.logMatchMode = logMatchMode
        self.logCaseSensitive = logCaseSensitive
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, content
        case commandTemplate, commandPicks
        case logText, logFilter, logMatchMode, logCaseSensitive
        case updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        commandTemplate = try c.decodeIfPresent(String.self, forKey: .commandTemplate) ?? ""
        commandPicks = try c.decodeIfPresent([String: PlaceholderPick].self, forKey: .commandPicks) ?? [:]
        logText = try c.decodeIfPresent(String.self, forKey: .logText) ?? ""
        logFilter = try c.decodeIfPresent(String.self, forKey: .logFilter) ?? ""
        logMatchMode = try c.decodeIfPresent(LogMatchMode.self, forKey: .logMatchMode) ?? .any
        logCaseSensitive = try c.decodeIfPresent(Bool.self, forKey: .logCaseSensitive) ?? false
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    /// Parse `content` into a `KEY → value` map. Skips blank lines and `#` comments.
    /// Strips surrounding single/double quotes from values.
    var envMap: [String: String] {
        var map: [String: String] = [:]
        for line in content.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            guard let eqIdx = line.firstIndex(of: "=") else { continue }
            let key = String(line[line.startIndex..<eqIdx]).trimmingCharacters(in: .whitespaces)
            var value = String(line[line.index(after: eqIdx)...])
            if value.count >= 2,
               (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
               (value.hasPrefix("'") && value.hasSuffix("'")) {
                value = String(value.dropFirst().dropLast())
            }
            if !key.isEmpty {
                map[key] = value
            }
        }
        return map
    }
}
