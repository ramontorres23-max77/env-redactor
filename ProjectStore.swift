import Foundation
import Combine
import CryptoKit

final class ProjectStore: ObservableObject {
    @Published var projects: [Project] = []
    @Published var selectedID: UUID? = nil
    @Published private(set) var lastSavedAt: Date? = nil

    /// Set when the vault exists but can't be read. Saving is blocked so the file is never overwritten.
    @Published private(set) var loadError: String? = nil

    private let url: URL
    private let legacyURL: URL
    private var key: SymmetricKey?

    init() {
        let fm = FileManager.default
        let support = (try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? fm.temporaryDirectory
        let dir = support.appendingPathComponent(AppMode.isDemo ? "EnvRedactor-Demo" : "EnvRedactor", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        self.url = dir.appendingPathComponent("vault.enc")
        self.legacyURL = dir.appendingPathComponent("projects.json")
        load()
    }

    /// In-memory store for previews and screenshots: never touches the disk or the Keychain.
    init(preview projects: [Project]) {
        self.url = FileManager.default.temporaryDirectory.appendingPathComponent("envredactor-preview.enc")
        self.legacyURL = url
        self.projects = projects
        self.selectedID = projects.first?.id
        self.loadError = nil
    }

    var fileURL: URL { url }

    var selected: Project? {
        guard let id = selectedID else { return nil }
        return projects.first(where: { $0.id == id })
    }

    func load() {
        do {
            let key = try Vault.key(account: AppMode.isDemo ? "vault-key-demo" : "vault-key")
            self.key = key
            let fm = FileManager.default
            if fm.fileExists(atPath: url.path) {
                apply(try decode(Vault.open(Data(contentsOf: url), key: key)))
            } else if fm.fileExists(atPath: legacyURL.path) {
                try migrateLegacy(key: key)
            }
        } catch {
            loadError = String(localized: "Could not open your encrypted data: \(error.localizedDescription)\n\nFile: \(url.path)\n\nNothing will be saved until this is fixed, so the file stays untouched.")
        }
    }

    /// One-time upgrade from the old plaintext `projects.json`:
    /// encrypt, read back and compare, and only then delete the plaintext file.
    private func migrateLegacy(key: SymmetricKey) throws {
        let plain = try Data(contentsOf: legacyURL)
        let app = try decode(plain)
        let sealed = try Vault.seal(plain, key: key)
        guard try Vault.open(sealed, key: key) == plain else { throw Vault.VaultError.badFormat }
        try sealed.write(to: url, options: [.atomic])
        guard try Vault.open(Data(contentsOf: url), key: key) == plain else { throw Vault.VaultError.badFormat }
        try FileManager.default.removeItem(at: legacyURL)
        apply(app)
    }

    private func decode(_ data: Data) throws -> AppData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppData.self, from: data)
    }

    private func apply(_ app: AppData) {
        self.projects = app.projects
        self.lastSavedAt = app.savedAt
        self.selectedID = app.selectedID ?? app.projects.first?.id
    }

    func save() {
        guard loadError == nil, let key else { return }
        let app = AppData(version: 1, savedAt: Date(), selectedID: selectedID, projects: projects)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try Vault.seal(encoder.encode(app), key: key)
            try data.write(to: url, options: [.atomic])
            self.lastSavedAt = app.savedAt
        } catch {
            print("[ProjectStore] save error:", error)
        }
    }

    @discardableResult
    func newProject(name: String) -> Project {
        let p = Project(name: name)
        projects.append(p)
        selectedID = p.id
        save()
        return p
    }

    func delete(_ project: Project) {
        projects.removeAll { $0.id == project.id }
        if selectedID == project.id {
            selectedID = projects.first?.id
        }
        save()
    }

    func updateContent(_ id: UUID, content: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].content != content else { return }
        projects[idx].content = content
        projects[idx].updatedAt = Date()
        save()
    }

    func updateCommandTemplate(_ id: UUID, template: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].commandTemplate != template else { return }
        projects[idx].commandTemplate = template
        projects[idx].updatedAt = Date()
        save()
    }

    func setCommandPick(_ id: UUID, placeholder: String, pick: PlaceholderPick) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[idx].commandPicks[placeholder] = pick
        projects[idx].updatedAt = Date()
        save()
    }

    func clearCommandPick(_ id: UUID, placeholder: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].commandPicks[placeholder] != nil else { return }
        projects[idx].commandPicks.removeValue(forKey: placeholder)
        projects[idx].updatedAt = Date()
        save()
    }

    func clearAllCommandPicks(_ id: UUID) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard !projects[idx].commandPicks.isEmpty else { return }
        projects[idx].commandPicks.removeAll()
        projects[idx].updatedAt = Date()
        save()
    }

    func updateLogText(_ id: UUID, text: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].logText != text else { return }
        projects[idx].logText = text
        projects[idx].updatedAt = Date()
        save()
    }

    func updateLogFilter(_ id: UUID, filter: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].logFilter != filter else { return }
        projects[idx].logFilter = filter
        projects[idx].updatedAt = Date()
        save()
    }

    func updateLogMatchMode(_ id: UUID, mode: LogMatchMode) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].logMatchMode != mode else { return }
        projects[idx].logMatchMode = mode
        projects[idx].updatedAt = Date()
        save()
    }

    func updateLogCaseSensitive(_ id: UUID, value: Bool) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        guard projects[idx].logCaseSensitive != value else { return }
        projects[idx].logCaseSensitive = value
        projects[idx].updatedAt = Date()
        save()
    }

    func rename(_ id: UUID, name: String) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, projects[idx].name != trimmed else { return }
        projects[idx].name = trimmed
        projects[idx].updatedAt = Date()
        save()
    }

    func select(_ id: UUID?) {
        guard selectedID != id else { return }
        selectedID = id
        save()
    }

    private struct AppData: Codable {
        var version: Int
        var savedAt: Date
        var selectedID: UUID?
        var projects: [Project]
    }
}
