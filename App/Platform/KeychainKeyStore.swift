import Foundation
import Security
import LexCore

/// The user's API keys, one per provider, in the device Keychain only (ADR-0002, ADR-0003). This device
/// only, never synced, never logged. W0c wrote the minimal real version; S1 owns this file.
nonisolated struct KeychainKeyStore: KeyStore {
    private let service = "app.lexdaily.ios"

    init() {}

    /// The Anthropic account name predates ADR-0003 and must not change, or saved keys would vanish.
    private func account(_ provider: AIProvider) -> String {
        switch provider {
        case .anthropic: "anthropic-api-key"
        case .deepseek: "deepseek-api-key"
        }
    }

    func apiKey(for provider: AIProvider) -> String? {
        var query = baseQuery(provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
        return key
    }

    /// nil or empty deletes the key.
    func setAPIKey(_ k: String?, for provider: AIProvider) throws {
        guard let k, !k.isEmpty else { return try delete(provider) }
        let data = Data(k.utf8)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery(provider) as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery(provider)
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            try check(SecItemAdd(add as CFDictionary, nil))
        } else {
            try check(status)
        }
    }

    func delete(_ provider: AIProvider) throws {
        let status = SecItemDelete(baseQuery(provider) as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private func baseQuery(_ provider: AIProvider) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account(provider),
         kSecAttrSynchronizable as String: false]
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw KeychainKeyStoreError(status: status) }
    }
}

nonisolated struct KeychainKeyStoreError: Error, Equatable {
    let status: OSStatus
}
