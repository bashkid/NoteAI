//
//  AIConfigurationService.swift
//  NoteAI
//
//  The bridge later AI phases (actions, chat, RAG) depend on. Owns provider
//  enable/endpoint state (SwiftData), API keys (Keychain), dynamic model
//  discovery, and model-role routing. Concrete providers are built on demand
//  through the factory.
//

import Foundation
import SwiftData
import Observation
import os

@MainActor
@Observable
final class AIConfigurationService {
    private let context: ModelContext
    private let apiKeys: APIKeyStore
    /// Session used for provider traffic (injectable for tests).
    private let session: URLSession

    init(context: ModelContext, apiKeys: APIKeyStore, session: URLSession = .shared) {
        self.context = context
        self.apiKeys = apiKeys
        self.session = session
    }

    // MARK: Configuration

    /// Fetch (or lazily create) the persisted config for a provider.
    func config(for kind: AIProviderKind) -> AIProviderConfig {
        let raw = kind.rawValue
        var descriptor = FetchDescriptor<AIProviderConfig>(predicate: #Predicate { $0.providerKindRaw == raw })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let created = AIProviderConfig(kind: kind)
        context.insert(created)
        trySave()
        return created
    }

    var enabledProviderKinds: [AIProviderKind] {
        let descriptor = FetchDescriptor<AIProviderConfig>(predicate: #Predicate { $0.isEnabled })
        let configs = (try? context.fetch(descriptor)) ?? []
        return configs.map(\.kind)
    }

    func isEnabled(_ kind: AIProviderKind) -> Bool {
        config(for: kind).isEnabled
    }

    func setEnabled(_ enabled: Bool, for kind: AIProviderKind) {
        let cfg = config(for: kind)
        cfg.isEnabled = enabled
        cfg.updatedAt = .now
        trySave()
    }

    func setCustomBaseURL(_ url: String?, for kind: AIProviderKind) {
        let cfg = config(for: kind)
        let trimmed = url?.trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.customBaseURL = (trimmed?.isEmpty ?? true) ? nil : trimmed
        cfg.updatedAt = .now
        trySave()
    }

    /// The endpoint that will actually be used (custom override or catalog default).
    func resolvedBaseURL(for kind: AIProviderKind) -> String {
        let cfg = config(for: kind)
        if let custom = cfg.customBaseURL, !custom.isEmpty { return custom }
        return AIProviderCatalog.descriptor(for: kind).defaultBaseURL
    }

    // MARK: API keys (Keychain)

    func setAPIKey(_ key: String?, for kind: AIProviderKind) throws {
        try apiKeys.setKey(key, for: kind)
    }

    func apiKey(for kind: AIProviderKind) throws -> String? {
        try apiKeys.key(for: kind)
    }

    func hasAPIKey(for kind: AIProviderKind) -> Bool {
        apiKeys.hasKey(for: kind)
    }

    func removeAPIKey(for kind: AIProviderKind) throws {
        try apiKeys.removeKey(for: kind)
    }

    // MARK: Providers

    /// Build a ready-to-use provider for `kind` (throws if misconfigured).
    func provider(for kind: AIProviderKind) throws -> any AIProvider {
        let key = try apiKeys.key(for: kind)
        return try AIProviderFactory.make(
            kind: kind,
            baseURLOverride: config(for: kind).customBaseURL,
            apiKey: key,
            session: session
        )
    }

    // MARK: Audio transcription

    var hasTranscriptionModel: Bool { assignment(for: .transcription) != nil }

    /// Transcribe audio via the configured transcription provider (e.g. Whisper).
    func transcribeAudio(data: Data, filename: String, language: String? = nil) async throws -> String {
        guard let assignment = assignment(for: .transcription) else {
            throw AIError.notSupported("No transcription model configured. Set one in Settings → AI Providers.")
        }
        let provider = try provider(for: assignment.kind)
        guard let audioProvider = provider as? AudioTranscribing else {
            throw AIError.notSupported("\(assignment.kind.displayName) does not support audio transcription.")
        }
        return try await audioProvider.transcribeAudio(
            data: data,
            filename: filename,
            model: assignment.modelID,
            language: language
        )
    }

    // MARK: Model discovery

    func cachedModels(for kind: AIProviderKind) -> [AIModel] {
        config(for: kind).cachedModels
    }

    /// Discover models from the live endpoint and cache them.
    @discardableResult
    func refreshModels(for kind: AIProviderKind) async throws -> [AIModel] {
        guard AIProviderCatalog.descriptor(for: kind).supportsModelDiscovery else {
            throw AIError.notSupported("\(kind.displayName) does not support model discovery. Enter a model name manually.")
        }
        let provider = try provider(for: kind)
        let models = try await provider.availableModels()
        let cfg = config(for: kind)
        cfg.cachedModels = models
        trySave()
        return models
    }

    // MARK: Model-role routing

    func assignment(for role: ModelRole) -> ModelAssignment? {
        let raw = role.rawValue
        var descriptor = FetchDescriptor<ModelAssignment>(predicate: #Predicate { $0.roleRaw == raw })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func setAssignment(role: ModelRole, kind: AIProviderKind, modelID: String) {
        if let existing = assignment(for: role) {
            existing.providerKindRaw = kind.rawValue
            existing.modelID = modelID
            existing.updatedAt = .now
        } else {
            context.insert(ModelAssignment(role: role, kind: kind, modelID: modelID))
        }
        trySave()
    }

    func clearAssignment(role: ModelRole) {
        if let existing = assignment(for: role) {
            context.delete(existing)
            trySave()
        }
    }

    /// Resolve a role to a concrete provider + model id, ready to call.
    func resolve(role: ModelRole) throws -> (provider: any AIProvider, model: String) {
        guard let assignment = assignment(for: role) else {
            throw AIError.notSupported("No model assigned for the \(role.displayName) role.")
        }
        let provider = try provider(for: assignment.kind)
        return (provider, assignment.modelID)
    }

    /// Resolve for a role, falling back to any configured model so a single
    /// "default model" makes every AI action work.
    func resolvePreferred(role: ModelRole) throws -> (provider: any AIProvider, model: String) {
        if let resolved = try? resolve(role: role) {
            return resolved
        }
        if let fallback = anyAssignment() {
            let provider = try provider(for: fallback.kind)
            return (provider, fallback.modelID)
        }
        throw AIError.notSupported("No AI model is configured. Open Settings → AI Providers to add one.")
    }

    /// The most recently configured model assignment, if any.
    func anyAssignment() -> ModelAssignment? {
        var descriptor = FetchDescriptor<ModelAssignment>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// The current default model (kind + id), derived from the newest assignment.
    var defaultModel: (kind: AIProviderKind, modelID: String)? {
        guard let assignment = anyAssignment() else { return nil }
        return (assignment.kind, assignment.modelID)
    }

    /// Enable the provider and assign the given model to every role, making it
    /// the default used by all AI actions.
    func setDefaultModel(kind: AIProviderKind, modelID: String) {
        setEnabled(true, for: kind)
        // Assign to all chat roles; transcription requires a dedicated audio model.
        for role in ModelRole.chatRoles {
            setAssignment(role: role, kind: kind, modelID: modelID)
        }
    }

    /// Assign a dedicated audio model for voice-note transcription.
    func setTranscriptionModel(kind: AIProviderKind, modelID: String) {
        setEnabled(true, for: kind)
        setAssignment(role: .transcription, kind: kind, modelID: modelID)
    }

    var transcriptionModel: (kind: AIProviderKind, modelID: String)? {
        guard let assignment = assignment(for: .transcription) else { return nil }
        return (assignment.kind, assignment.modelID)
    }

    /// True if the provider has whatever credentials it needs to be used.
    func isConfigured(_ kind: AIProviderKind) -> Bool {
        let descriptor = AIProviderCatalog.descriptor(for: kind)
        if descriptor.requiresAPIKey { return hasAPIKey(for: kind) }
        return true
    }

    // MARK: Persistence

    private func trySave() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            AppLog.ai.error("AI config save failed: \(error, privacy: .public)")
        }
    }
}
