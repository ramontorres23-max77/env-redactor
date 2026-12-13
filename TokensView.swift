import SwiftUI
import AppKit

struct TokensView: View {
    @EnvironmentObject private var store: ProjectStore
    let projectID: UUID

    @State private var revealedKeys: Set<String> = []
    @State private var copyFlash: String? = nil
    @State private var showAdd = false
    @State private var addKey = ""
    @State private var addValue = ""
    @State private var pendingDelete: String? = nil

    private var project: Project? { store.projects.first { $0.id == projectID } }

    private var tokens: [(key: String, value: String)] {
        (project?.envMap ?? [:]).sorted { $0.key < $1.key }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if tokens.isEmpty { emptyState } else { list }
        }
        .sheet(isPresented: $showAdd) { addSheet }
        .confirmationDialog(
            pendingDelete.map { String(localized: "Delete “\($0)”?") } ?? String(localized: "Delete?"),
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { key in
            Button("Delete", role: .destructive) { removeToken(key: key); pendingDelete = nil }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack {
            Text("Tokens: \(tokens.count)")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button(action: { addKey = ""; addValue = ""; showAdd = true }) {
                Label("New token", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    // MARK: - Add sheet

    private var addSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New token").font(.headline)
            VStack(alignment: .leading, spacing: 4) {
                Text("Key").font(.caption).foregroundStyle(.secondary)
                TextField("e.g. OPENAI_API_KEY", text: $addKey)
                    .font(.system(.body, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: addKey) { _ in
                        let up = addKey.uppercased()
                        if addKey != up { addKey = up }
                    }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Value").font(.caption).foregroundStyle(.secondary)
                TextField("sk-...", text: $addValue)
                    .textFieldStyle(.roundedBorder)
            }
            HStack {
                Button("Cancel", role: .cancel) { showAdd = false }
                Spacer()
                Button("Add") {
                    let k = addKey.trimmingCharacters(in: .whitespaces)
                    let v = addValue.trimmingCharacters(in: .whitespaces)
                    if !k.isEmpty && !v.isEmpty { appendToken(key: k, value: v) }
                    showAdd = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    addKey.trimmingCharacters(in: .whitespaces).isEmpty ||
                    addValue.trimmingCharacters(in: .whitespaces).isEmpty
                )
            }
        }
        .padding(24).frame(width: 420)
    }

    // MARK: - List

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(tokens, id: \.key) { t in
                    HStack(spacing: 8) {
                        Text(t.key)
                            .font(.system(.body, design: .monospaced))
                            .fontWeight(.medium)
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        if revealedKeys.contains(t.key) {
                            Text(t.value)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text(String(repeating: "•", count: min(t.value.count, 24)))
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }

                        Button(action: {
                            if revealedKeys.contains(t.key) { revealedKeys.remove(t.key) }
                            else { revealedKeys.insert(t.key) }
                        }) {
                            Image(systemName: revealedKeys.contains(t.key) ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                        .help(LocalizedStringKey(revealedKeys.contains(t.key) ? "Hide" : "Reveal"))

                        Button(action: { copyToken(value: t.value, key: t.key) }) {
                            Label(
                                LocalizedStringKey(copyFlash == t.key ? "✓" : "Copy"),
                                systemImage: copyFlash == t.key ? "checkmark" : "doc.on.doc"
                            )
                            .font(.caption)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(role: .destructive, action: { pendingDelete = t.key }) {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Delete")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                    )
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "key.slash").font(.system(size: 40)).foregroundStyle(.tertiary)
            Text("No tokens yet").foregroundStyle(.secondary)
            Text("Add them in the Env tab (KEY=value) or click New token")
                .font(.caption).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Mutations

    private func appendToken(key: String, value: String) {
        guard let p = project else { return }
        let sep = p.content.isEmpty || p.content.hasSuffix("\n") ? "" : "\n"
        store.updateContent(projectID, content: p.content + sep + "\(key)=\(value)")
    }

    private func removeToken(key: String) {
        guard let p = project else { return }
        let filtered = p.content.components(separatedBy: "\n").filter { line in
            let t = line.trimmingCharacters(in: .whitespaces)
            guard let eq = t.firstIndex(of: "=") else { return true }
            return String(t[..<eq]).trimmingCharacters(in: .whitespaces) != key
        }
        store.updateContent(projectID, content: filtered.joined(separator: "\n"))
    }

    private func copyToken(value: String, key: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        copyFlash = key
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if copyFlash == key { copyFlash = nil }
        }
    }
}
