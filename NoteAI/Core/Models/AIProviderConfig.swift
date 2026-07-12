//
//  AIProviderConfig.swift
//  NoteAI
//
//  Persisted, non-secret configuration for a provider. API keys are NOT stored
//  here — they live in the Keychain via `APIKeyStore`.
//

import Foundation
import SwiftData

@Model
final class AIProviderConfig {
    /// Raw value of `AIProviderKind`; unique so each provider has one config.
    @Attribute(.unique) var providerKindRaw: String

    var isEnabled: Bool
    /// User override for the endpoint; nil means "use the catalog default".
    var customBaseURL: String?
    /// JSON-encoded cache of the last discovered model list.
    var cachedModelsData: Data?
    var updatedAt: Date

    init(
        kind: AIProviderKind,
        isEnabled: Bool = false,
        customBaseURL: String? = nil,
        cachedModelsData: Data? = nil,
        updatedAt: Date = .now
    ) {
        self.providerKindRaw = kind.rawValue
        self.isEnabled = isEnabled
        self.customBaseURL = customBaseURL
        self.cachedModelsData = cachedModelsData
        self.updatedAt = updatedAt
    }
}

extension AIProviderConfig {
    var kind: AIProviderKind {
        AIProviderKind(rawValue: providerKindRaw) ?? .custom
    }

    var cachedModels: [AIModel] {
        get {
            guard let cachedModelsData else { return [] }
            return (try? JSONDecoder().decode([AIModel].self, from: cachedModelsData)) ?? []
        }
        set {
            cachedModelsData = try? JSONEncoder().encode(newValue)
            updatedAt = .now
        }
    }
}
