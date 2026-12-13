import SwiftUI
import AppKit

struct LogsView: View {
    @EnvironmentObject private var store: ProjectStore
    let projectID: UUID

    @State private var copyFlash: Bool = false

    private var project: Project? {
        store.projects.first(where: { $0.id == projectID })
    }

    private var logText: Binding<String> {
        Binding(
            get: { project?.logText ?? "" },
            set: { store.updateLogText(projectID, text: $0) }
        )
    }

    private var filterInput: Binding<String> {
        Binding(
            get: { project?.logFilter ?? "" },
            set: { store.updateLogFilter(projectID, filter: $0) }
        )
    }

    private var matchMode: Binding<LogMatchMode> {
        Binding(
            get: { project?.logMatchMode ?? .any },
            set: { store.updateLogMatchMode(projectID, mode: $0) }
        )
    }

    private var caseSensitive: Binding<Bool> {
        Binding(
            get: { project?.logCaseSensitive ?? false },
            set: { store.updateLogCaseSensitive(projectID, value: $0) }
        )
    }

    private var result: LogFilterResult {
        LogFilter.filter(
            log: logText.wrappedValue,
            filterInput: filterInput.wrappedValue,
            mode: matchMode.wrappedValue,
            caseSensitive: caseSensitive.wrappedValue
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            inputSection
            Divider()
            filterBar
            Divider()
            resultsSection
            Divider()
            footer
        }
    }

    // MARK: - Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Paste your server logs")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !logText.wrappedValue.isEmpty {
                    Text("Lines: \(logText.wrappedValue.components(separatedBy: "\n").count)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                    Button("Clear log") { logText.wrappedValue = "" }
                        .buttonStyle(.borderless)
                        .font(.caption)
                }
            }
            TextEditor(text: logText)
                .font(.system(.caption, design: .monospaced))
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

    // MARK: - Filter

    private var filterBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .foregroundStyle(.secondary)
                TextField("Filter (e.g. worker error 401)", text: filterInput)
                    .textFieldStyle(.plain)
                    .font(.system(.body, design: .monospaced))
                if !filterInput.wrappedValue.isEmpty {
                    Button(action: { filterInput.wrappedValue = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )

            Picker("", selection: matchMode) {
                Text("Any").tag(LogMatchMode.any)
                Text("All").tag(LogMatchMode.all)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 160)
            .help("Any = OR · All = AND. Separate words with spaces.")

            Toggle(isOn: caseSensitive) {
                Text("Aa").font(.caption.weight(.medium))
            }
            .toggleStyle(.button)
            .help("Case sensitive")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Results

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Filtered lines")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !logText.wrappedValue.isEmpty && !filterInput.wrappedValue.isEmpty {
                    Text("\(result.matchCount) of \(result.totalLines)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            resultsBox
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var resultsBox: some View {
        ScrollView {
            if logText.wrappedValue.isEmpty {
                placeholder("Paste a log above to get started.")
            } else if filterInput.wrappedValue.isEmpty {
                placeholder("Type a word in the filter to see matches.")
            } else if result.lines.isEmpty {
                placeholder("No matching lines.")
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(result.lines) { match in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(match.id)")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .frame(minWidth: 44, alignment: .trailing)
                            Text(highlightedLine(match))
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        Divider()
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
        )
        .frame(minHeight: 140, maxHeight: .infinity)
    }

    private func placeholder(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
    }

    private func highlightedLine(_ match: LogMatch) -> AttributedString {
        var attr = AttributedString(match.line)
        for range in match.matches {
            guard let lower = AttributedString.Index(range.lowerBound, within: attr),
                  let upper = AttributedString.Index(range.upperBound, within: attr) else { continue }
            attr[lower..<upper].backgroundColor = Color.yellow.opacity(0.4)
        }
        return attr
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Spacer()
            Button(action: copy) {
                Label(
                    LocalizedStringKey(copyFlash ? "Copied!" : "Copy filtered lines"),
                    systemImage: copyFlash ? "checkmark" : "doc.on.doc"
                )
            }
            .buttonStyle(.borderedProminent)
            .disabled(result.lines.isEmpty)
            .keyboardShortcut("c", modifiers: [.command, .shift])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func copy() {
        let text = result.lines.map { $0.line }.joined(separator: "\n")
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        copyFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copyFlash = false }
    }
}
