import Foundation

struct RedactionResult {
    let output: String
    let count: Int
}

enum Redactor {

    // MARK: - Allow lists

    /// Keys whose values are NEVER secrets — safe to show always.
    /// Extend with `neverRedact` in ~/Library/Application Support/EnvRedactor/keys.json.
    private static let neverRedact = Set<String>([
        "NODE_ENV", "PORT", "TZ", "LOG_LEVEL", "DEBUG",
        "APP_URL", "PUBLIC_URL", "BACKEND_URL", "FRONTEND_URL", "BASE_URL",
        "SMTP_HOST", "SMTP_PORT", "SMTP_FROM",
        "JWT_EXPIRES_IN", "REFRESH_TOKEN_EXPIRES_IN",
        "SENTRY_ENVIRONMENT", "SENTRY_TRACES_SAMPLE_RATE",
        "S3_BUCKET", "S3_REGION", "AWS_REGION",
    ] + userKeys.neverRedact)

    /// Keys masked only when strict mode is ON.
    /// Public/personal IDs, contact info, infra slugs — not secret per se,
    /// but you may not want to share publicly.
    /// Extend with `strictOnly` in ~/Library/Application Support/EnvRedactor/keys.json.
    private static let strictOnlyKeys = Set<String>([
        "ADMIN_EMAIL", "SMTP_USER", "BASIC_AUTH_USER", "VAPID_SUBJECT",
        "FACEBOOK_APP_ID", "META_PIXEL_ID", "GA4_MEASUREMENT_ID",
        "AWS_ACCOUNT_ID", "R2_ACCOUNT_ID", "R2_ENDPOINT", "S3_ENDPOINT",
        "SENTRY_ORG_SLUG",
    ] + userKeys.strictOnly)

    /// Optional per-user key lists, kept outside the source tree.
    private struct UserKeys: Decodable {
        var neverRedact: [String] = []
        var strictOnly: [String] = []
    }

    private static let userKeys: UserKeys = {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
              let data = try? Data(contentsOf: support.appendingPathComponent("EnvRedactor/keys.json")),
              let keys = try? JSONDecoder().decode(UserKeys.self, from: data)
        else { return UserKeys() }
        return keys
    }()

    // MARK: - Detection patterns

    /// Words that mean "this is a secret" when found as a `_`-delimited token.
    private static let secretWords: Set<String> = [
        "SECRET", "PASSWORD", "PASS", "TOKEN", "CREDENTIAL", "AUTH",
        "HASH",          // TELEGRAM_API_HASH, signing hashes
        "DSN",           // SENTRY_DSN — auth key embedded in URL
    ]

    /// Phrases that mean "this is a secret" when found anywhere in the key.
    private static let secretPhrases: [String] = [
        "API_KEY", "PRIVATE_KEY", "PUBLIC_KEY", "ACCESS_KEY", "ENCRYPTION_KEY",
        "CLIENT_SECRET", "APP_SECRET", "CLIENT_KEY",
        "SESSION_STRING",       // TELEGRAM_SESSION_STRING
        "DATABASE_URL",         // DATABASE_URL, SHADOW_DATABASE_URL — connection strings
    ]

    // MARK: - Public API

    static func redact(_ input: String, strict: Bool = true) -> RedactionResult {
        let lines = input.components(separatedBy: "\n")
        var output: [String] = []
        var count = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Empty / comment → keep as-is
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                output.append(line)
                continue
            }

            guard let eqIdx = line.firstIndex(of: "=") else {
                output.append(line)
                continue
            }

            let key   = String(line[line.startIndex..<eqIdx])
            let value = String(line[line.index(after: eqIdx)...])
            let keyUpper = key.trimmingCharacters(in: .whitespaces).uppercased()

            // Empty value → keep
            if value.trimmingCharacters(in: .whitespaces).isEmpty {
                output.append(line)
                continue
            }

            if shouldRedactKey(keyUpper, strict: strict) {
                output.append("\(key)=*******")
                count += 1
            } else if let urlResult = redactURLCreds(value) {
                output.append("\(key)=\(urlResult.output)")
                count += urlResult.count
            } else if strict, let masked = redactSensitiveValue(keyUpper, value: value) {
                // Strict-mode heuristics: phone numbers, hex account IDs, etc.
                output.append("\(key)=\(masked)")
                count += 1
            } else {
                output.append(line)
            }
        }

        return RedactionResult(output: output.joined(separator: "\n"), count: count)
    }

    // MARK: - Internals

    private static func shouldRedactKey(_ key: String, strict: Bool) -> Bool {
        if neverRedact.contains(key) { return false }
        if key.hasSuffix("_CONCURRENCY") { return false }
        if key.hasSuffix("_ENABLED") || key.hasSuffix("_MODE") || key.hasSuffix("_PROVIDER") { return false }
        if key.hasSuffix("_RATE") || key.hasSuffix("_DAYS") || key.hasSuffix("_MS") { return false }

        if strictOnlyKeys.contains(key) { return strict }

        let words = Set(key.split(separator: "_").map(String.init))
        if !secretWords.intersection(words).isEmpty { return true }

        for phrase in secretPhrases where key.contains(phrase) { return true }

        return false
    }

    /// `postgres://user:pass@host` → `postgres://user:*******@host`
    /// `https://key@sentry.io`    → `https://*******@sentry.io`
    private static func redactURLCreds(_ value: String) -> RedactionResult? {
        var result = value
        var count = 0

        // Pattern 1 — user:password@host  (standard auth URL)
        if let regex = try? NSRegularExpression(pattern: #"://([^:/\s@]+):([^@\s]+)@"#) {
            let range = NSRange(result.startIndex..., in: result)
            let matches = regex.matches(in: result, range: range)
            if !matches.isEmpty {
                result = regex.stringByReplacingMatches(
                    in: result, options: [], range: NSRange(result.startIndex..., in: result),
                    withTemplate: "://$1:*******@"
                )
                count += matches.count
            }
        }

        // Pattern 2 — key@host (no colon — e.g. Sentry DSN: https://hex@o123.sentry.io)
        if let regex = try? NSRegularExpression(pattern: #"://([A-Fa-f0-9]{16,})@"#) {
            let range = NSRange(result.startIndex..., in: result)
            let matches = regex.matches(in: result, range: range)
            if !matches.isEmpty {
                result = regex.stringByReplacingMatches(
                    in: result, options: [], range: NSRange(result.startIndex..., in: result),
                    withTemplate: "://*******@"
                )
                count += matches.count
            }
        }

        return count > 0 ? RedactionResult(output: result, count: count) : nil
    }

    /// Strict-mode heuristic masking for values that look sensitive
    /// regardless of key name (phone numbers, long hex IDs, etc.)
    private static func redactSensitiveValue(_ key: String, value: String) -> String? {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)

        // Brazilian phone number: starts with 55 + 10-11 digits (total 12-13)
        if let regex = try? NSRegularExpression(pattern: #"^55[1-9]\d{9,10}$"#),
           regex.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) != nil {
            return "*******"
        }

        // Pure numeric, 10+ digits → likely an account/platform ID
        if v.allSatisfy(\.isNumber), v.count >= 10 {
            return "*******"
        }

        return nil
    }
}
