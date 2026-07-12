//
//  KeychainStore.swift
//  NoteAI
//
//  Thin, testable wrapper over the Keychain for storing secrets. API keys and
//  other credentials live here — never in SwiftData or UserDefaults.
//

import Foundation
import Security

nonisolated enum KeychainError: LocalizedError {
    case unexpectedStatus(OSStatus)
    case dataEncoding

    var errorDescription: String? {
        switch self {
        case let .unexpectedStatus(status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "Unknown error"
            return "Keychain error \(status): \(message)"
        case .dataEncoding:
            return "Failed to encode the secret."
        }
    }
}

/// Abstraction so higher layers (and tests) don't depend on the Keychain directly.
nonisolated protocol SecretStoring: Sendable {
    func setSecret(_ value: String?, for account: String) throws
    func secret(for account: String) throws -> String?
    func removeSecret(for account: String) throws
}

nonisolated struct KeychainStore: SecretStoring {
    /// Service namespace grouping all of this app's items.
    let service: String

    init(service: String = (Bundle.main.bundleIdentifier ?? "finnova.NoteAI") + ".secrets") {
        self.service = service
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    func setSecret(_ value: String?, for account: String) throws {
        guard let value else {
            try removeSecret(for: account)
            return
        }
        guard let data = value.data(using: .utf8) else { throw KeychainError.dataEncoding }

        let query = baseQuery(account: account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        switch updateStatus {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(insert as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError.unexpectedStatus(addStatus) }
        default:
            throw KeychainError.unexpectedStatus(updateStatus)
        }
    }

    func secret(for account: String) throws -> String? {
        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
                return nil
            }
            return value
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func removeSecret(for account: String) throws {
        let status = SecItemDelete(baseQuery(account: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
