import Foundation

/// Detect lines in an env-style document that re-define a KEY already used earlier.
/// Blank lines and `#` comments are skipped. Comparison is case-insensitive (env
/// keys are conventionally uppercase, and we treat `KEY` / `key` as duplicates).
enum DuplicateFinder {

    /// Set of 0-indexed line numbers that contain a duplicate KEY.
    /// Every line participating in a duplicate (first AND repeats) is included,
    /// so the highlight covers all occurrences.
    static func duplicateLineIndices(in text: String) -> Set<Int> {
        let lines = text.components(separatedBy: "\n")
        var keyToLines: [String: [Int]] = [:]

        for (idx, line) in lines.enumerated() {
            guard let key = parseKey(line) else { continue }
            keyToLines[key, default: []].append(idx)
        }

        var result: Set<Int> = []
        for (_, indices) in keyToLines where indices.count > 1 {
            result.formUnion(indices)
        }
        return result
    }

    /// Returns duplicated KEYs (uppercased) with the 1-indexed line numbers
    /// where each occurs. Sorted by key name.
    static func duplicateKeys(in text: String) -> [(key: String, lines: [Int])] {
        let lines = text.components(separatedBy: "\n")
        var keyToLines: [String: [Int]] = [:]

        for (idx, line) in lines.enumerated() {
            guard let key = parseKey(line) else { continue }
            keyToLines[key, default: []].append(idx + 1)
        }

        return keyToLines
            .filter { $0.value.count > 1 }
            .map { (key: $0.key, lines: $0.value) }
            .sorted { $0.key < $1.key }
    }

    private static func parseKey(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("#") { return nil }
        guard let eqIdx = line.firstIndex(of: "=") else { return nil }
        let key = String(line[line.startIndex..<eqIdx])
            .trimmingCharacters(in: .whitespaces)
            .uppercased()
        return key.isEmpty ? nil : key
    }
}
