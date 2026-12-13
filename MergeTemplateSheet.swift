import SwiftUI
import AppKit

struct MergeTemplateSheet: View {
    let projectID: UUID
    @EnvironmentObject private var store: ProjectStore
    @Environment(\.dismiss) private var dismiss

    @State private var templateText: String = ""
    @State private var appendMissing: Bool = true
    @State private var promptCopied: Bool = false

    init(projectID: UUID, initialTemplate: String = "") {
        self.projectID = projectID
        _templateText = State(initialValue: initialTemplate)
    }

    private var project: Project? {
        store.projects.first(where: { $0.id == projectID })
    }

    private var result: EnvMergeResult {
        guard let project else {
            return EnvMergeResult(
                merged: "",
                restored: [],
                missingInCurrent: [],
                missingInTemplate: [],
                appendedMissing: false
            )
        }
        return EnvMerger.merge(
            template: templateText,
            current: project.content,
            appendMissing: appendMissing
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            instructions
            Divider()
            panes
            Divider()
            footer
        }
        .frame(minWidth: 960, minHeight: 640)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "square.grid.3x3")
                .foregroundStyle(.tint)
            Text("Apply categorized template")
                .font(.headline)
            if let name = project?.name {
                Text("·")
                    .foregroundStyle(.tertiary)
                Text(name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Close") { dismiss() }
                .keyboardShortcut(.escape)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var instructions: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Workflow: copy the masked env → ask an AI assistant to organize it → paste the result below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("The app keeps the assistant’s comments and replaces each ******* with this project’s real value.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button(action: copyPromptHelper) {
                Label(
                    LocalizedStringKey(promptCopied ? "Prompt copied!" : "Copy suggested prompt"),
                    systemImage: promptCopied ? "checkmark" : "text.quote"
                )
                .font(.caption)
            }
            .buttonStyle(.bordered)
            .help("Copies a ready-made prompt to send to an AI assistant along with the masked env.")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var panes: some View {
        HSplitView {
            templatePane
                .frame(minWidth: 360)
            previewPane
                .frame(minWidth: 360)
        }
    }

    private var templatePane: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Categorized template (paste the assistant’s output)")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: $templateText)
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .background(Color(nsColor: .textBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
        }
        .padding(12)
    }

    private var previewPane: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Preview with real values")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !templateText.isEmpty {
                    Text("Lines: \(result.merged.components(separatedBy: "\n").count)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            ScrollView {
                Text(result.merged.isEmpty ? "—" : result.merged)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )
        }
        .padding(12)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            stats
            actions
        }
        .padding(16)
    }

    @ViewBuilder
    private var stats: some View {
        HStack(spacing: 14) {
            statBadge(
                icon: "checkmark.circle.fill",
                color: .green,
                text: String(localized: "Restored: \(result.restored.count)"),
                tooltip: result.restored.isEmpty
                    ? String(localized: "No KEY in the template matches your env.")
                    : result.restored.joined(separator: "\n")
            )

            if !result.missingInCurrent.isEmpty {
                statBadge(
                    icon: "questionmark.circle.fill",
                    color: .orange,
                    text: String(localized: "No value in env: \(result.missingInCurrent.count)"),
                    tooltip: String(localized: "These will stay as ******* in the result:") + "\n\n" + result.missingInCurrent.joined(separator: "\n")
                )
            }

            if !result.missingInTemplate.isEmpty {
                if appendMissing {
                    statBadge(
                        icon: "plus.circle.fill",
                        color: .blue,
                        text: String(localized: "Appended under “Others”: \(result.missingInTemplate.count)"),
                        tooltip: result.missingInTemplate.joined(separator: "\n")
                    )
                } else {
                    statBadge(
                        icon: "exclamationmark.triangle.fill",
                        color: .red,
                        text: String(localized: "Will be DISCARDED: \(result.missingInTemplate.count)"),
                        tooltip: String(localized: "Turn on the option below to append them.") + "\n\n" + result.missingInTemplate.joined(separator: "\n")
                    )
                }
            }

            Spacer()
        }
    }

    private func statBadge(icon: String, color: Color, text: String, tooltip: String) -> some View {
        Label(text, systemImage: icon)
            .foregroundStyle(color)
            .font(.caption)
            .labelStyle(.titleAndIcon)
            .help(tooltip)
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Toggle("Append env keys missing from the template", isOn: $appendMissing)
                .toggleStyle(.checkbox)
                .help("Keeps the current env KEYs the template left out, under a “# ── Others ──” header.")

            Spacer()

            Button("Cancel") { dismiss() }
                .keyboardShortcut(.escape)

            Button("Apply to project") { apply() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(templateText.trimmingCharacters(in: .whitespaces).isEmpty)
                .help("Replaces the project content with the preview above.")
        }
    }

    // MARK: - Actions

    private func apply() {
        guard let project else { return }
        store.updateContent(project.id, content: result.merged)
        dismiss()
    }

    private func copyPromptHelper() {
        let prompt = String(
            localized: "merge.prompt",
            defaultValue: """
            Reorganize the env below grouping it by category, using headers in this format:

            # ── Category name ──────────────────────────────

            Keep the asterisks (*******) untouched in values that are already masked — never invent real values. Keep exactly the same KEYs and unmasked values. Return only the reorganized env, with no extra comments.

            Env:
            """
        )
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(prompt, forType: .string)
        promptCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { promptCopied = false }
    }
}
