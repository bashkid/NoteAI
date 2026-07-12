//
//  APIKeyStore.swift
//  NoteAI
//
//  Typed access to provider API keys, backed by any `SecretStoring` (Keychain in
//  production, in-memory in tests).
//

import Foundation

nonisolated struct APIKeyStore: Sendable {
    private let store: any SecretStoring

    init(store: any SecretStoring) {
        self.store = store
    }

    private func account(for kind: AIProviderKind) -> String {
        "ai.apikey.\(kind.rawValue)"
    }

    func setKey(_ key: String?, for kind: AIProviderKind) throws {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        try store.setSecret(trimmed?.isEmpty == true ? nil : trimmed, for: account(for: kind))
    }

    func key(for kind: AIProviderKind) throws -> String? {
        try store.secret(for: account(for: kind))
    }

    func hasKey(for kind: AIProviderKind) -> Bool {
        ((try? key(for: kind)) ?? nil)?.isEmpty == false
    }

    func removeKey(for kind: AIProviderKind) throws {
        try store.removeSecret(for: account(for: kind))
    }
}
