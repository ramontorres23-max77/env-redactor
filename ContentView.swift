import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject private var store: ProjectStore

    @State private var strictMode: Bool = true
    @State private var showDuplicates: Bool = false
    @State private var searchTerm: String = ""
    @State private var searchMatchIndex: Int = 0
    @State private var detailTab: DetailTab = .env
    @State private var copyFlash: CopyFlash? = nil
    @State private var showMergeSheet: Bool = false

    @State private var newProjectAlert: Bool = false
    @State private var newProjectName: String = ""

    @State private var renameTarget: Project? = nil
    @State private var renameValue: String = ""

    @State private var deleteTarget: Project? = nil

    enum CopyFlash { case masked, raw }
    enum DetailTab: Hashable { case env, commands, logs, encoder, tokens }

    init(initialTab: DetailTab = .env) {
        _detailTab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .alert("New project", isPresented: $newProjectAlert) {
            TextField("Name", text: $newProjectName)
            Button("Create") {
                let trimmed = newProjectName.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty { store.newProject(name: trimmed) }
                newProjectName = ""
            }
            Button("Cancel", role: .cancel) { newProjectName = "" }
        } message: {
            Text("e.g. Production, Local Dev, Staging")
        }
        .alert(
            "Rename project",
            isPresented: Binding(
                get: { renameTarget != nil },
                set: { if !$0 { renameTarget = nil } }
            )
        ) {
            TextField("Name", text: $renameValue)
            Button("Save") {
                if let target = renameTarget {
                    store.rename(target.id, name: renameValue)
                }
                renameTarget = nil
                renameValue = ""
            }
            Button("Cancel", role: .cancel) {
                renameTarget = nil
                renameValue = ""
            }
        }
        .confirmationDialog(
            deleteTarget.map { String(localized: "Delete “\($0.name)”?") } ?? String(localized: "Delete project?"),
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { project in
            Button("Delete", role: .destructive) { store.delete(project) }
            Button("Cancel", role: .cancel) { }
        } message: { _ in
            Text("This can’t be undone. This project’s env vars will be removed.")
        }
        .sheet(isPresented: $showMergeSheet) {
            if let id = store.selectedID {
                MergeTemplateSheet(projectID: id)
                    .environmentObject(store)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .envRequestNewProject)) { _ in
            newProjectName = ""
            newProjectAlert = true
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: Binding(
                get: { store.selectedID },
                set: { store.select($0) }
            )) {
                Section("Projects") {
                    ForEach(store.projects) { project in
                        sidebarRow(project)
                            .tag(project.id)
                            .contextMenu {
                                Button("Rename") {
                                    renameTarget = project
                                    renameValue = project.name
                                }
                                Divider()
                                Button("Delete", role: .destructive) {
                                    deleteTarget = project
                                }
                            }
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            Button(action: {
                newProjectName = ""
                newProjectAlert = true
            }) {
                Label("New project", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(10)
            .keyboardShortcut("n", modifiers: .command)
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 340)
    }

    private func sidebarRow(_ project: Project) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(project.name)
                    .lineLimit(1)
                Text(metaText(project))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
    }

    private func metaText(_ project: Project) -> String {
        let lines = project.content
            .components(separatedBy: "\n")
            .filter {
                let t = $0.trimmingCharacters(in: .whitespaces)
                return !t.isEmpty && !t.hasPrefix("#")
            }
            .count
        return String(localized: "Lines: \(lines)")
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if let project = store.selected {
            projectDetail(project)
        } else {
            emptyDetail
        }
    }

    private var emptyDetail: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
            Text(LocalizedStringKey(store.projects.isEmpty ? "No projects yet" : "Select a project"))
                .font(.title3)
                .foregroundStyle(.secondary)
            if store.projects.isEmpty {
                Text("Create your first project to get started.")
                    .foregroundStyle(.tertiary)
                Button(action: {
                    newProjectName = ""
                    newProjectAlert = true
                }) {
                    Label("New project", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func projectDetail(_ project: Project) -> some View {
        VStack(spacing: 0) {
            detailHeader(project: project)
            Divider()

            switch detailTab {
            case .env:
                envEditor(project)
            case .commands:
                CommandsView(projectID: project.id)
            case .logs:
                LogsView(projectID: project.id)
            case .encoder:
                ScrollView {
                    UrlEncoderView(envMap: project.envMap)
                        .padding(.vertical, 4)
                }
            case .tokens:
                TokensView(projectID: project.id)
            }
        }
    }

    private func detailHeader(project: Project) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield")
                .foregroundStyle(.tint)
            Text(project.name)
                .font(.headline)

            Spacer()

            Picker("", selection: $detailTab) {
                Label("Env", systemImage: "doc.text")
                    .labelStyle(.iconOnly).tag(DetailTab.env)
                Label("Commands", systemImage: "terminal")
                    .labelStyle(.iconOnly).tag(DetailTab.commands)
                Label("Logs", systemImage: "list.bullet.rectangle")
                    .labelStyle(.iconOnly).tag(DetailTab.logs)
                Label("Encode", systemImage: "lock.rotation")
                    .labelStyle(.iconOnly).tag(DetailTab.encoder)
                Label("Tokens", systemImage: "key")
                    .labelStyle(.iconOnly).tag(DetailTab.tokens)
            }
            .pickerStyle(.segmented)
            .frame(width: 225)
            .help("Env · Commands · Logs · URL Encoder · Tokens")

            if detailTab == .env {
                Toggle(isOn: $showDuplicates) {
                    Label("Duplicates", systemImage: "rectangle.on.rectangle.angled")
                        .labelStyle(.titleAndIcon)
                }
                .toggleStyle(.button)
                .help("Highlights in orange every line whose KEY appears more than once.")

                Toggle("Strict mode", isOn: $strictMode)
                    .toggleStyle(.switch)
                    .help("Also masks public IDs, usernames, emails and phone numbers.")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func envEditor(_ project: Project) -> some View {
        let result = Redactor.redact(project.content, strict: strictMode)
        let lineCount = project.content
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .count
        let duplicateLines: Set<Int> = showDuplicates
            ? DuplicateFinder.duplicateLineIndices(in: project.content)
            : []
        let searchRanges: [NSRange] = computeSearchRanges(in: project.content, term: searchTerm)
        let safeMatchIndex = searchRanges.isEmpty ? 0 : min(max(searchMatchIndex, 0), searchRanges.count - 1)
        let currentMatch: NSRange? = searchRanges.isEmpty ? nil : searchRanges[safeMatchIndex]

        VStack(spacing: 0) {
            // Toolbar
            HStack(spacing: 8) {
                Button(action: { copyMasked(result: result) }) {
                    Label(
                        LocalizedStringKey(copyFlash == .masked ? "Copied!" : "Copy masked"),
                        systemImage: copyFlash == .masked ? "checkmark" : "doc.on.doc"
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(project.content.isEmpty)
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button(action: { copyRaw(project: project) }) {
                    Label(
                        LocalizedStringKey(copyFlash == .raw ? "Copied!" : "Copy raw"),
                        systemImage: copyFlash == .raw ? "checkmark" : "exclamationmark.triangle"
                    )
                }
                .disabled(project.content.isEmpty)
                .help("Copies without masking — use it only to paste into your hosting panel.")

                Button(action: { showMergeSheet = true }) {
                    Label("Apply template", systemImage: "square.grid.3x3")
                }
                .help("Paste an env reorganized by an AI assistant (with *******) and the app fills in this project’s real values.")

                Spacer()

                if !project.content.isEmpty {
                    HStack(spacing: 8) {
                        Text("Masked: \(result.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()

                        if showDuplicates && !duplicateLines.isEmpty {
                            Text("·")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                            Label(
                                "Duplicates: \(duplicateLines.count)",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .labelStyle(.titleAndIcon)
                            .monospacedDigit()
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            Divider()

            // Search bar with Next/Prev navigation
            searchBar(matchCount: searchRanges.count, currentIndex: safeMatchIndex)

            Divider()

            // Editor (native NSTextView wrap)
            HighlightingTextEditor(
                text: Binding(
                    get: { project.content },
                    set: { store.updateContent(project.id, content: $0) }
                ),
                highlightedLines: duplicateLines,
                searchRanges: searchRanges,
                currentMatchRange: currentMatch
            )

            Divider()

            // Footer
            HStack {
                Text("Lines: \(lineCount)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let saved = store.lastSavedAt {
                    Text("Saved \(savedRelative(saved))")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        // Clamp the navigation index whenever search or content shifts.
        .onChange(of: searchTerm) { _ in searchMatchIndex = 0 }
        .onChange(of: project.content) { _ in
            if searchMatchIndex >= searchRanges.count { searchMatchIndex = 0 }
        }
    }

    // MARK: - Search bar

    private func searchBar(matchCount: Int, currentIndex: Int) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search  (⏎ next · ⌘G next · ⇧⌘G previous)", text: $searchTerm)
                    .textFieldStyle(.plain)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit { goToNext(matchCount: matchCount) }

                if !searchTerm.isEmpty {
                    if matchCount > 0 {
                        Text("\(currentIndex + 1) / \(matchCount)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()

                        Button(action: { goToPrev(matchCount: matchCount) }) {
                            Image(systemName: "chevron.up")
                        }
                        .buttonStyle(.borderless)
                        .help("Previous (⇧⌘G)")
                        .keyboardShortcut("g", modifiers: [.command, .shift])

                        Button(action: { goToNext(matchCount: matchCount) }) {
                            Image(systemName: "chevron.down")
                        }
                        .buttonStyle(.borderless)
                        .help("Next (⌘G)")
                        .keyboardShortcut("g", modifiers: .command)
                    } else {
                        Text("no matches")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }

                    Button(action: { searchTerm = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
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

            if searchTerm.isEmpty {
                Text("⌘F also works — native macOS find bar")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func goToNext(matchCount: Int) {
        guard matchCount > 0 else { return }
        searchMatchIndex = (searchMatchIndex + 1) % matchCount
    }

    private func goToPrev(matchCount: Int) {
        guard matchCount > 0 else { return }
        searchMatchIndex = (searchMatchIndex - 1 + matchCount) % matchCount
    }

    private func computeSearchRanges(in text: String, term: String) -> [NSRange] {
        let trimmed = term.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !text.isEmpty else { return [] }
        let ns = text as NSString
        var result: [NSRange] = []
        var pos = 0
        while pos < ns.length {
            let searchIn = NSRange(location: pos, length: ns.length - pos)
            let found = ns.range(of: trimmed, options: .caseInsensitive, range: searchIn)
            if found.location == NSNotFound { break }
            result.append(found)
            pos = found.location + max(found.length, 1)
        }
        return result
    }

    // MARK: - Actions

    private func copyMasked(result: RedactionResult) {
        copyToPasteboard(result.output, flash: .masked)
    }

    private func copyRaw(project: Project) {
        copyToPasteboard(project.content, flash: .raw)
    }

    private func copyToPasteboard(_ text: String, flash: CopyFlash) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        copyFlash = flash
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if copyFlash == flash { copyFlash = nil }
        }
    }

    private func savedRelative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
