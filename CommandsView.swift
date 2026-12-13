import SwiftUI
import AppKit

struct CommandsView: View {
    @EnvironmentObject private var store: ProjectStore
    let projectID: UUID

    @State private var copyFlash: Bool = false

    private var project: Project? {
        store.projects.first(where: { $0.id == projectID })
    }

    private var template: Binding<String> {
        Binding(
            get: { project?.commandTemplate ?? "" },
            set: { store.updateCommandTemplate(projectID, template: $0) }
        )
    }

    private var picks: [String: PlaceholderPick] {
        project?.commandPicks ?? [:]
    }

    private var env: [String: String] {
        project?.envMap ?? [:]
    }

    private var result: SubstitutionResult {
        CommandSubstitutor.substitute(
            template: template.wrappedValue,
            env: env,
            picks: picks
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            inputSection
            Divider()

            if !result.resolved.isEmpty {
                placeholdersSection
                Divider()
            }

            outputSection
            Divider()
            footer
        }
    }

    // MARK: - Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Paste a command with placeholders or env keys")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !env.isEmpty && !template.wrappedValue.isEmpty {
                    Button("Fill keys") {
                        let (filled, _) = CommandSubstitutor.autoFill(template: template.wrappedValue, env: env)
                        template.wrappedValue = filled
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Detects env keys in the command and replaces their values with this project’s real values")
                }
                if env.isEmpty {
                    Label("The Env tab is empty — nothing to substitute", systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            TextEditor(text: template)
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .background(Color(nsColor: .textBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
                .frame(minHeight: 100, idealHeight: 140)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Placeholders

    private var placeholdersSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if !result.unresolved.isEmpty {
                    Label("Pending: \(result.unresolved.count)", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if result.autoCount > 0 {
                    Label("Auto: \(result.autoCount)", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                if result.pickedCount > 0 {
                    Label("Saved: \(result.pickedCount)", systemImage: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
                Spacer()
                if !picks.isEmpty {
                    Button(action: { store.clearAllCommandPicks(projectID) }) {
                        Label("Clear all choices", systemImage: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .help("Removes saved manual values and env choices for this project.")
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(result.resolved, id: \.placeholder.original) { rp in
                        PlaceholderRow(
                            resolved: rp,
                            env: env,
                            onPickEnv: { key in
                                store.setCommandPick(projectID, placeholder: rp.placeholder.original, pick: .envKey(key))
                            },
                            onPickManual: { value in
                                store.setCommandPick(projectID, placeholder: rp.placeholder.original, pick: .manual(value))
                            },
                            onClear: {
                                store.clearCommandPick(projectID, placeholder: rp.placeholder.original)
                            }
                        )
                    }
                }
            }
            .frame(maxHeight: 220)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Output

    private var outputSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Result")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                Text(result.filled.isEmpty ? "—" : result.filled)
                    .textSelection(.enabled)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )
            .frame(minHeight: 110, idealHeight: 180)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Button(action: { template.wrappedValue = "" }) {
                Label("Clear command", systemImage: "trash")
            }
            .disabled(template.wrappedValue.isEmpty)

            Spacer()

            Button(action: copy) {
                Label(
                    LocalizedStringKey(copyFlash ? "Copied!" : "Copy result"),
                    systemImage: copyFlash ? "checkmark" : "doc.on.doc"
                )
            }
            .buttonStyle(.borderedProminent)
            .disabled(template.wrappedValue.isEmpty)
            .keyboardShortcut("c", modifiers: [.command, .shift])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Actions

    private func copy() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(result.filled, forType: .string)
        copyFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copyFlash = false }
    }
}

// MARK: - Row

private struct PlaceholderRow: View {
    let resolved: ResolvedPlaceholder
    let env: [String: String]
    let onPickEnv: (String) -> Void
    let onPickManual: (String) -> Void
    let onClear: () -> Void

    @State private var manualAlert: Bool = false
    @State private var manualInput: String = ""

    private var suggestions: [String] {
        CommandSubstitutor.suggestions(for: resolved.placeholder.identifier, env: env)
    }

    private var stateColor: Color {
        switch resolved.state {
        case .auto:       return .green
        case .picked:     return .blue
        case .unresolved: return .orange
        }
    }

    private var stateIcon: String {
        switch resolved.state {
        case .auto:       return "checkmark.circle.fill"
        case .picked:     return "pin.fill"
        case .unresolved: return "exclamationmark.triangle.fill"
        }
    }

    private var stateLabel: String {
        switch resolved.state {
        case .auto(let key):                 return "auto: \(key)"
        case .picked(.envKey(let key)):      return "env: \(key)"
        case .picked(.manual):               return String(localized: "manual value")
        case .unresolved:                    return String(localized: "pending")
        }
    }

    private var preview: String {
        guard let v = resolved.value else { return "" }
        if v.count > 40 { return String(v.prefix(40)) + "…" }
        return v
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: stateIcon)
                .foregroundStyle(stateColor)
                .frame(width: 16)

            Text(resolved.placeholder.original)
                .font(.system(.body, design: .monospaced))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(stateColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))

            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            VStack(alignment: .leading, spacing: 1) {
                Text(stateLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !preview.isEmpty {
                    Text(preview)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            Menu {
                if !suggestions.isEmpty {
                    Section("Suggestions: \(resolved.placeholder.identifier)") {
                        ForEach(suggestions.prefix(8), id: \.self) { key in
                            Button(key) { onPickEnv(key) }
                        }
                    }
                }
                let allKeys = env.keys.sorted()
                let extras = allKeys.filter { !suggestions.prefix(8).contains($0) }
                if !extras.isEmpty {
                    Section("Other env vars") {
                        ForEach(extras, id: \.self) { key in
                            Button(key) { onPickEnv(key) }
                        }
                    }
                }
                Divider()
                Button("Manual value…") {
                    manualInput = ""
                    manualAlert = true
                }
                if case .picked = resolved.state {
                    Divider()
                    Button("Clear choice", role: .destructive) { onClear() }
                } else if case .auto = resolved.state {
                    // user can override an auto by picking something else (Menu items above)
                    EmptyView()
                }
            } label: {
                Text(LocalizedStringKey(resolved.state == .unresolved ? "Select…" : "Change"))
                    .font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .alert("Manual value for \(resolved.placeholder.original)", isPresented: $manualAlert) {
            TextField("Value", text: $manualInput)
            Button("OK") {
                if !manualInput.isEmpty { onPickManual(manualInput) }
                manualInput = ""
            }
            Button("Cancel", role: .cancel) { manualInput = "" }
        } message: {
            Text("Saved in this project and reused in future substitutions. Handy for JWTs and runtime tokens.")
        }
    }
}
