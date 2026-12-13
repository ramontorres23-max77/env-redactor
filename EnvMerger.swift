import Foundation

/// Result of merging a categorized template with the project's current env values.
struct EnvMergeResult {
    /// Full merged text — template's structure + project's real values restored.
    let merged: String
    /// KEYs whose `*******` placeholder got replaced with a real value from the project.
    let restored: [String]
    /// Template KEYs that don't exist in the project — their values stay masked.
    let missingInCurrent: [String]
    /// Project KEYs that don't appear in the template — would be lost if not appended.
    let missingInTemplate: [String]
    /// Whether `missingInTemplate` keys were actually appended to the merged output.
    let appendedMissing: Bool
}

/// Merge a template like:
///
///     # ── Core ──
///     NODE_ENV=production
///     JWT_SECRET=*******
///
/// …with a project env that has the real `JWT_SECRET` value, producing:
///
///     # ── Core ──
///     NODE_ENV=production
///     JWT_SECRET=abc123def456
///
/// Rules:
/// - Comments (`#`) and blank lines from the template are kept verbatim.
/// - Template values that look masked (`***`+ asterisks) are replaced with the
///   real value from the project, matched by KEY (case-insensitive).
/// - Template values that aren't masked are kept as-is (Claude's call).
/// - If `appendMissing` is true, KEYs present in the project but absent from the
///   template are appended under a `# ── Others ──` header at the end.
enum EnvMerger {

    static func merge(template: String, current: String, appendMissing: Bool) -> EnvMergeResult {
        let currentMap = parseEnv(current)
        let templateMap = parseEnv(template)
        let templateKeys = Set(templateMap.keys)

        var lines: [String] = []
        var restored: [String] = []
        var missingInCurrent: [String] = []

        for line in template.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                lines.append(line)
                continue
            }

            guard let eqIdx = line.firstIndex(of: "=") else {
                lines.append(line)
                continue
            }

            let key = String(line[line.startIndex..<eqIdx]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: eqIdx)...])

            if isMaskedValue(value) {
                if let realValue = currentMap[key.uppercased()] {
                    lines.append("\(key)=\(realValue)")
                    restored.append(key)
                } else {
                    lines.append(line)
                    missingInCurrent.append(key)
                }
            } else {
                lines.append(line)
            }
        }

        let currentKeys = Set(currentMap.keys)
        let missingInTemplate = Array(currentKeys.subtracting(templateKeys)).sorted()

        var appended = false
        if appendMissing && !missingInTemplate.isEmpty {
            if let last = lines.last, !last.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.append("")
            }
            lines.append("# ── " + String(localized: "Others") + " ─────────────────────────────────────────────────")
            for key in missingInTemplate {
                if let value = currentMap[key] {
                    lines.append("\(key)=\(value)")
                }
            }
            appended = true
        }

        return EnvMergeResult(
            merged: lines.joined(separator: "\n"),
            restored: restored.sorted(),
            missingInCurrent: missingInCurrent.sorted(),
            missingInTemplate: missingInTemplate,
            appendedMissing: appended
        )
    }

    /// True if the value contains a masked segment — 3+ consecutive asterisks
    /// anywhere in the value. Catches:
    ///   - Fully masked:    `JWT_SECRET=*******`
    ///   - URL creds:       `DATABASE_URL=postgres://user:*******@host/db`
    ///   - Quoted masked:   `KEY="*******"`
    /// 1-2 asterisks don't count (would false-trigger on stray Markdown emphasis).
    static func isMaskedValue(_ value: String) -> Bool {
        return value.range(of: "\\*{3,}", options: .regularExpression) != nil
    }

    /// Same shape as `Project.envMap` but standalone (used on both the template
    /// and current env without needing a Project instance).
    private static func parseEnv(_ text: String) -> [String: String] {
        var map: [String: String] = [:]
        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            guard let eqIdx = line.firstIndex(of: "=") else { continue }
            let key = String(line[line.startIndex..<eqIdx])
                .trimmingCharacters(in: .whitespaces)
                .uppercased()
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
