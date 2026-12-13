import Foundation

/// One placeholder detected inside a command template.
struct DetectedPlaceholder: Hashable {
    /// Exact substring as it appears in the template, e.g. `"<seu JWT>"`.
    let original: String
    /// Normalized identifier extracted from the placeholder, e.g. `"JWT"`.
    let identifier: String
    let kind: Kind

    enum Kind: Hashable {
        case dollarBrace      // ${KEY}
        case handlebars       // {{KEY}}
        case bashSimple       // $KEY (uppercase only — avoids matching $0, $1, $RANDOM…)
        case angleExact       // <KEY> where KEY looks like an env key (uppercase + underscores)
        case angleFreeform    // <seu JWT>, <your token>, <something here>
    }

    /// True if the kind is a "strict" pattern that names a key directly (vs. a freeform hint).
    var isStrict: Bool {
        switch kind {
        case .dollarBrace, .handlebars, .bashSimple, .angleExact: return true
        case .angleFreeform: return false
        }
    }
}

/// State of a single placeholder after running substitution.
enum ResolutionState: Hashable {
    case auto(envKey: String)               // resolved automatically from env (single match)
    case picked(PlaceholderPick)            // resolved because the user explicitly picked
    case unresolved                         // needs user action
}

struct ResolvedPlaceholder: Hashable {
    let placeholder: DetectedPlaceholder
    let state: ResolutionState
    let value: String?                       // the actual value substituted in, if any
}

struct SubstitutionResult {
    let filled: String
    let resolved: [ResolvedPlaceholder]      // every detected placeholder, in template order

    var unresolved: [ResolvedPlaceholder] {
        resolved.filter { $0.state == .unresolved }
    }
    var autoCount: Int {
        resolved.filter { if case .auto = $0.state { return true } else { return false } }.count
    }
    var pickedCount: Int {
        resolved.filter { if case .picked = $0.state { return true } else { return false } }.count
    }
}

enum CommandSubstitutor {

    /// Auto-fills a raw shell command by detecting ENV_KEY_NAME patterns and
    /// replacing adjacent quoted/assigned placeholder values with stored env values.
    ///
    /// Example: `launchctl setenv FOO 'placeholder'` → `launchctl setenv FOO 'realvalue'`
    ///
    /// Handles: `KEY='old'`, `KEY="old"`, `KEY=bare`, `KEY 'old'`, `KEY "old"`
    /// Sorted by key length DESC so KEY_EXTENDED matches before KEY.
    static func autoFill(template: String, env: [String: String]) -> (filled: String, keys: [String]) {
        var result = template
        var subbed: [String] = []

        for (key, value) in env.sorted(by: { $0.key.count > $1.key.count }) {
            guard result.contains(key) else { continue }
            let k = NSRegularExpression.escapedPattern(for: key)

            let cases: [(String, String)] = [
                ("\(k)='[^']*'",       "\(key)='\(value)'"),
                ("\(k)=\"[^\"]*\"",    "\(key)='\(value)'"),
                ("\(k)=[^\\s'\"]+",    "\(key)=\(value)"),
                ("\(k)\\s+'[^']*'",    "\(key) '\(value)'"),
                ("\(k)\\s+\"[^\"]*\"", "\(key) '\(value)'"),
            ]

            for (pattern, replacement) in cases {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                if let match = regex.firstMatch(in: result, range: NSRange(result.startIndex..., in: result)),
                   let range = Range(match.range, in: result) {
                    result.replaceSubrange(range, with: replacement)
                    subbed.append(key)
                    break
                }
            }
        }
        return (result, subbed)
    }


    private static let stopWords: Set<String> = [
        "seu", "sua", "your", "the", "a", "an", "do", "da", "de",
        "aqui", "here", "é", "is", "must", "should", "será", "will",
        "tu", "su", "el", "la", "aquí", "es",
    ]

    private static let patterns: [(regex: NSRegularExpression, kind: DetectedPlaceholder.Kind)] = {
        let raw: [(String, DetectedPlaceholder.Kind)] = [
            (#"\$\{([A-Za-z_][A-Za-z0-9_]*)\}"#, .dollarBrace),
            (#"\{\{([A-Za-z_][A-Za-z0-9_]*)\}\}"#, .handlebars),
            (#"\$([A-Z][A-Z0-9_]+)"#,             .bashSimple),
            (#"<([A-Z][A-Z0-9_]+)>"#,             .angleExact),
            (#"<([^>\n]+)>"#,                     .angleFreeform),
        ]
        return raw.map { (try! NSRegularExpression(pattern: $0.0), $0.1) }
    }()

    /// Detect every placeholder in `template`, dropping duplicates of the same exact substring
    /// and skipping ranges already claimed by an earlier (higher-priority) pattern.
    static func detect(in template: String) -> [DetectedPlaceholder] {
        var hits: [(range: Range<String.Index>, placeholder: DetectedPlaceholder)] = []
        let fullRange = NSRange(template.startIndex..., in: template)

        for (regex, kind) in patterns {
            for match in regex.matches(in: template, options: [], range: fullRange) {
                guard let outerRange = Range(match.range, in: template) else { continue }
                if hits.contains(where: { $0.range.overlaps(outerRange) }) { continue }
                guard match.numberOfRanges >= 2,
                      let innerRange = Range(match.range(at: 1), in: template) else { continue }

                let original = String(template[outerRange])
                let inner = String(template[innerRange])
                let identifier = normalize(inner, kind: kind)

                hits.append((outerRange, DetectedPlaceholder(
                    original: original,
                    identifier: identifier,
                    kind: kind
                )))
            }
        }

        // Sort by appearance order, then dedupe by `original`
        hits.sort { $0.range.lowerBound < $1.range.lowerBound }
        var seen: Set<String> = []
        var result: [DetectedPlaceholder] = []
        for h in hits {
            if seen.contains(h.placeholder.original) { continue }
            seen.insert(h.placeholder.original)
            result.append(h.placeholder)
        }
        return result
    }

    private static func normalize(_ inner: String, kind: DetectedPlaceholder.Kind) -> String {
        switch kind {
        case .dollarBrace, .handlebars, .bashSimple, .angleExact:
            return inner.uppercased()
        case .angleFreeform:
            let words = inner
                .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .map(String.init)
                .filter { !stopWords.contains($0.lowercased()) }
            return words.joined(separator: "_").uppercased()
        }
    }

    /// Score env keys against a placeholder identifier. Higher = better match.
    /// Returns keys with a non-zero score, sorted best-first.
    static func suggestions(for identifier: String, env: [String: String]) -> [String] {
        guard !identifier.isEmpty else { return env.keys.sorted() }
        let upper = identifier.uppercased()
        let upperWords = Set(upper.split(separator: "_").map(String.init))

        var scored: [(String, Int)] = []
        for key in env.keys {
            let upperKey = key.uppercased()
            var score = 0

            if upperKey == upper {
                score = 1_000
            } else if upperKey.contains(upper) {
                score = 200 - upperKey.count
            } else if upper.contains(upperKey) {
                score = 100 - upperKey.count
            } else {
                let keyWords = Set(upperKey.split(separator: "_").map(String.init))
                let overlap = upperWords.intersection(keyWords).count
                if overlap > 0 { score = overlap * 10 }
            }

            if score > 0 { scored.append((key, score)) }
        }
        scored.sort { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            return lhs.0 < rhs.0
        }
        return scored.map(\.0)
    }

    /// Build the filled command. Logic per placeholder:
    /// 1. If user already picked → use that.
    /// 2. Else if strict pattern (`${X}`, `$X`, `{{X}}`, `<X>`) and `X` is in env → auto-fill.
    /// 3. Else if freeform with exactly one fuzzy match → auto-fill.
    /// 4. Else → unresolved (user must pick).
    static func substitute(
        template: String,
        env: [String: String],
        picks: [String: PlaceholderPick]
    ) -> SubstitutionResult {
        let detected = detect(in: template)
        var resolved: [ResolvedPlaceholder] = []
        var replacements: [(original: String, value: String)] = []

        for ph in detected {
            // 1. User pick wins.
            if let pick = picks[ph.original] {
                let value: String? = {
                    switch pick {
                    case .envKey(let k): return env[k]
                    case .manual(let v): return v
                    }
                }()
                if let v = value {
                    resolved.append(.init(placeholder: ph, state: .picked(pick), value: v))
                    replacements.append((ph.original, v))
                } else {
                    // Picked envKey no longer exists in env — treat as unresolved.
                    resolved.append(.init(placeholder: ph, state: .unresolved, value: nil))
                }
                continue
            }

            // 2. Strict pattern direct hit.
            if ph.isStrict, let v = env[ph.identifier] {
                resolved.append(.init(placeholder: ph, state: .auto(envKey: ph.identifier), value: v))
                replacements.append((ph.original, v))
                continue
            }

            // 3. Single fuzzy match.
            let candidates = suggestions(for: ph.identifier, env: env)
            if candidates.count == 1, let v = env[candidates[0]] {
                resolved.append(.init(placeholder: ph, state: .auto(envKey: candidates[0]), value: v))
                replacements.append((ph.original, v))
                continue
            }

            // 4. Unresolved.
            resolved.append(.init(placeholder: ph, state: .unresolved, value: nil))
        }

        // Apply replacements. Sort by original-length DESC so we don't replace a substring
        // of a longer placeholder accidentally (e.g. `${FOO}` vs `${FOO_BAR}`).
        var filled = template
        for (original, value) in replacements.sorted(by: { $0.original.count > $1.original.count }) {
            filled = filled.replacingOccurrences(of: original, with: value)
        }

        return SubstitutionResult(filled: filled, resolved: resolved)
    }
}
