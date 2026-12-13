import SwiftUI
import AppKit

// MARK: - Pure encoding logic

enum UrlEncoder {

    // Characters that must be percent-encoded in URL userinfo (password field):
    //   @  → host separator (CRITICAL — breaks every URL parser)
    //   $  → shell variable expansion in .env / docker-compose / hosting panels
    //   #  → fragment delimiter
    //   ?  → query delimiter
    //   /  → path delimiter
    //   [  ] → IPv6 literal delimiters
    //   %  → must encode existing % to avoid creating invalid %XX sequences
    private static let mustEncode = "@$#?/[]%"

    static func encodePassword(_ raw: String) -> String {
        var out = ""
        for scalar in raw.unicodeScalars {
            if mustEncode.unicodeScalars.contains(scalar) {
                out += String(format: "%%%02X", scalar.value)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    struct UrlResult {
        let corrected: String
        let encodedChars: [Character]   // unique chars that were replaced
        let alreadySafe: Bool
    }

    /// Returns `(result: UrlResult?, error: String?)` — exactly one will be non-nil.
    static func encodeUrl(_ rawUrl: String) -> (result: UrlResult?, error: String?) {
        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("://") else {
            return (nil, String(localized: "Invalid URL — it must contain ://\nExample: redis://user:password@host:6379"))
        }

        let schemeEnd = trimmed.range(of: "://")!.upperBound
        let scheme    = String(trimmed[trimmed.startIndex..<schemeEnd])
        let rest      = String(trimmed[schemeEnd...])

        guard let lastAt = rest.lastIndex(of: "@") else {
            return (UrlResult(corrected: trimmed, encodedChars: [], alreadySafe: true), nil)
        }

        let credsPart = String(rest[rest.startIndex..<lastAt])
        let hostPart  = String(rest[rest.index(after: lastAt)...])

        guard let colonIdx = credsPart.firstIndex(of: ":") else {
            return (UrlResult(corrected: trimmed, encodedChars: [], alreadySafe: true), nil)
        }

        let user     = String(credsPart[credsPart.startIndex..<colonIdx])
        let password = String(credsPart[credsPart.index(after: colonIdx)...])

        let encoded  = encodePassword(password)
        let changed  = Set(password.filter { encodePassword(String($0)) != String($0) })
        let chars    = Array(changed).sorted()

        let corrected = "\(scheme)\(user):\(encoded)@\(hostPart)"
        return (UrlResult(corrected: corrected, encodedChars: chars, alreadySafe: encoded == password), nil)
    }

    struct StringResult {
        let encoded: String
        let encodedChars: [Character]
        let alreadySafe: Bool
    }

    static func encodeString(_ raw: String) -> StringResult {
        let encoded = encodePassword(raw)
        let changed = Set(raw.filter { encodePassword(String($0)) != String($0) })
        let chars   = Array(changed).sorted()
        return StringResult(encoded: encoded, encodedChars: chars, alreadySafe: encoded == raw)
    }
}

// MARK: - Main view

struct UrlEncoderView: View {
    /// Optional env map from the current project — used for quick-pick shortcuts.
    let envMap: [String: String]

    @State private var urlInput: String = ""
    @State private var urlResult: UrlEncoder.UrlResult? = nil
    @State private var urlError: String? = nil
    @State private var passwordInput: String = ""
    @State private var copyFlash: CopyTarget? = nil

    enum CopyTarget: Equatable { case url, password }

    init(envMap: [String: String], initialURL: String = "") {
        self.envMap = envMap
        _urlInput = State(initialValue: initialURL)
        _urlResult = State(initialValue: initialURL.isEmpty ? nil : UrlEncoder.encodeUrl(initialURL).result)
    }

    // Keys in the project that look like connection URLs
    private var urlKeys: [(key: String, value: String)] {
        envMap
            .filter { $0.value.contains("://") }
            .sorted { $0.key < $1.key }
            .map { (key: $0.key, value: $0.value) }
    }

    var body: some View {
        VStack(spacing: 0) {
            urlSection
            Divider()
            passwordSection
            Spacer(minLength: 0)
        }
    }

    // MARK: URL section

    private var urlSection: some View {
        VStack(alignment: .leading, spacing: 8) {

            HStack(spacing: 6) {
                Image(systemName: "link")
                    .foregroundStyle(.tint)
                Text("URL / Connection String")
                    .font(.headline)
            }

            Text("Percent-encodes special characters in the password (@, $, #…) that break URL parsers. Use it for REDIS_URL, DATABASE_URL or any connection string.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // Quick-pick from project env
            if !urlKeys.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Text("Project:")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        ForEach(urlKeys, id: \.key) { item in
                            Button(item.key) {
                                urlInput = item.value
                                urlResult = nil
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help(item.value.count > 80 ? String(item.value.prefix(80)) + "…" : item.value)
                        }
                    }
                }
            }

            // Input
            TextEditor(text: $urlInput)
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .background(Color(nsColor: .textBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
                .frame(minHeight: 52, maxHeight: 80)
                .onChange(of: urlInput) { _ in urlResult = nil; urlError = nil }

            // Actions
            HStack(spacing: 8) {
                Button(action: encodeUrl) {
                    Label("Encode URL", systemImage: "lock.rotation")
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)

                Button(action: { urlInput = ""; urlResult = nil; urlError = nil }) {
                    Label("Clear", systemImage: "trash")
                }
                .disabled(urlInput.isEmpty)
            }

            // Result
            if let err = urlError {
                urlErrorView(err)
            } else if let r = urlResult {
                urlResultView(r)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func urlErrorView(_ msg: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(msg)
                .font(.caption)
                .foregroundStyle(.primary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func urlResultView(_ r: UrlEncoder.UrlResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: r.alreadySafe ? "checkmark.seal.fill" : "checkmark.circle.fill")
                    .foregroundStyle(r.alreadySafe ? Color.green : Color.blue)
                Text(LocalizedStringKey(r.alreadySafe
                     ? "URL is already safe — no problematic characters found"
                     : "Fixed URL — use this one in your config"))
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer(minLength: 0)
                copyButton(value: r.corrected, target: .url)
            }

            Text(r.corrected)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )

            if !r.alreadySafe {
                encodedCharsBadges(r.encodedChars)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(r.alreadySafe ? Color.green.opacity(0.06) : Color.blue.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(r.alreadySafe ? Color.green.opacity(0.3) : Color.blue.opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: Password section

    private var passwordSection: some View {
        VStack(alignment: .leading, spacing: 8) {

            HStack(spacing: 6) {
                Image(systemName: "key.horizontal")
                    .foregroundStyle(.tint)
                Text("Standalone password")
                    .font(.headline)
            }

            Text("Encodes any string — handy for encoding a password before building the URL by hand.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            TextField("p@ss$word!", text: $passwordInput)
                .font(.system(.body, design: .monospaced))
                .textFieldStyle(.roundedBorder)

            if !passwordInput.isEmpty {
                let r = UrlEncoder.encodeString(passwordInput)
                passwordResultView(r)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func passwordResultView(_ r: UrlEncoder.StringResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: r.alreadySafe ? "checkmark.seal.fill" : "checkmark.circle.fill")
                    .foregroundStyle(r.alreadySafe ? Color.green : Color.blue)
                Text(LocalizedStringKey(r.alreadySafe ? "No problematic characters" : "Encoded version"))
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer(minLength: 0)
                copyButton(value: r.encoded, target: .password)
            }

            Text(r.encoded)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )

            if !r.alreadySafe {
                encodedCharsBadges(r.encodedChars)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(r.alreadySafe ? Color.green.opacity(0.06) : Color.blue.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(r.alreadySafe ? Color.green.opacity(0.3) : Color.blue.opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: Shared sub-views

    private func copyButton(value: String, target: CopyTarget) -> some View {
        Button(action: { copyToPasteboard(value, target: target) }) {
            Label(
                LocalizedStringKey(copyFlash == target ? "Copied!" : "Copy"),
                systemImage: copyFlash == target ? "checkmark" : "doc.on.doc"
            )
            .font(.caption)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func encodedCharsBadges(_ chars: [Character]) -> some View {
        let map: [Character: String] = [
            "@": "%40", "$": "%24", "#": "%23", "?": "%3F",
            "/": "%2F", "[": "%5B", "]": "%5D", "%": "%25"
        ]
        return HStack(spacing: 4) {
            ForEach(chars, id: \.self) { ch in
                let encoded = map[ch] ?? String(format: "%%%02X", ch.asciiValue ?? 0)
                Text("\(String(ch)) → \(encoded)")
                    .font(.system(.caption2, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
        }
    }

    // MARK: Actions

    private func encodeUrl() {
        let trimmed = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let out = UrlEncoder.encodeUrl(trimmed)
        urlResult = out.result
        urlError  = out.error
    }

    private func copyToPasteboard(_ value: String, target: CopyTarget) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        copyFlash = target
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if copyFlash == target { copyFlash = nil }
        }
    }
}
