import Foundation
import CryptoKit
import Security

/// Encrypts the app data at rest with AES-256-GCM.
/// The 256-bit key is generated on first launch and stored in the macOS login Keychain.
enum Vault {
    /// File header so we never mistake another file for vault data.
    private static let magic = Data("ENVR1".utf8)
    private static let service = "EnvRedactor"

    enum VaultError: LocalizedError {
        case keychain(OSStatus)
        case badFormat

        var errorDescription: String? {
            switch self {
            case .keychain(let status):
                let msg = SecCopyErrorMessageString(status, nil) as String? ?? "\(status)"
                return String(localized: "Keychain error: \(msg)")
            case .badFormat:
                return String(localized: "The data file is not a valid Env Redactor vault.")
            }
        }
    }

    /// Reads the key from the Keychain, creating it only when none exists yet.
    /// Any other Keychain failure (e.g. access denied) throws, so a key is never silently replaced.
    static func key(account: String) throws -> SymmetricKey {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]

        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecSuccess, let data = item as? Data, data.count == 32 {
            return SymmetricKey(data: data)
        }
        guard status == errSecItemNotFound else { throw VaultError.keychain(status) }

        let newKey = SymmetricKey(size: .bits256)
        var add = base
        add[kSecValueData as String] = newKey.withUnsafeBytes { Data($0) }
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
        let addStatus = SecItemAdd(add as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw VaultError.keychain(addStatus) }
        return newKey
    }

    static func seal(_ plaintext: Data, key: SymmetricKey) throws -> Data {
        guard let combined = try AES.GCM.seal(plaintext, using: key).combined else { throw VaultError.badFormat }
        return magic + combined
    }

    static func open(_ data: Data, key: SymmetricKey) throws -> Data {
        guard data.starts(with: magic) else { throw VaultError.badFormat }
        let box = try AES.GCM.SealedBox(combined: data.dropFirst(magic.count))
        return try AES.GCM.open(box, using: key)
    }
}

/// `--demo` runs the app on a separate, throwaway data folder and Keychain key,
/// with no lock screen — handy for trying the app or taking screenshots.
/// It can never read your real data: the folder and the key are both different.
enum AppMode {
    static let isDemo = ProcessInfo.processInfo.arguments.contains("--demo")
}
