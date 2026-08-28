//
//  AICoreTypes.swift
//  NoteAI
//
//  Provider-agnostic value types shared across the AI layer. All are
//  `nonisolated` + `Sendable` so they can flow freely between the main actor
//  (UI) and the background work that talks to providers.
//

import Foundation

// MARK: - Provider identity

nonisolated enum AIProviderKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case openAI
    case anthropic
    case gemini
    case nvidia
    case groq
    case openRouter
    case deepSeek
    case mistral
    case together
    case fireworks
    case perplexity
    case cohere
    case azureOpenAI
    case ollama
    case lmStudio
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .gemini: return "Google Gemini"
        case .nvidia: return "NVIDIA"
        case .groq: return "Groq"
        case .openRouter: return "OpenRouter"
        case .deepSeek: return "DeepSeek"
        case .mistral: return "Mistral"
        case .together: return "Together AI"
        case .fireworks: return "Fireworks"
        case .perplexity: return "Perplexity"
        case .cohere: return "Cohere"
        case .azureOpenAI: return "Azure OpenAI"
        case .ollama: return "Ollama"
        case .lmStudio: return "LM Studio"
        case .custom: return "Custom Endpoint"
        }
    }
}

// MARK: - Model roles

/// A functional role that a specific model can be assigned to. Lets the user
/// route "coding" tasks to one model and "vision" to another.
nonisolated enum ModelRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case writing
    case reasoning
    case coding
    case vision
    case translation
    case fast
    case offline
    case cheap
    case transcription

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .writing: return "Writing"
        case .reasoning: return "Reasoning"
        case .coding: return "Coding"
        case .vision: return "Vision"
        case .translation: return "Translation"
        case .fast: return "Fast"
        case .offline: return "Offline"
        case .cheap: return "Cheap"
        case .transcription: return "Transcription"
        }
    }

    var systemImage: String {
        switch self {
        case .writing: return "pencil.line"
        case .reasoning: return "brain"
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .vision: return "eye"
        case .translation: return "character.bubble"
        case .fast: return "bolt"
        case .offline: return "wifi.slash"
        case .cheap: return "dollarsign.circle"
        case .transcription: return "waveform"
        }
    }

    /// Roles that a general-purpose chat model can serve. Transcription needs a
    /// dedicated audio model, so it is excluded from the blanket default.
    static var chatRoles: [ModelRole] {
        allCases.filter { $0 != .transcription }
    }
}

// MARK: - Chat primitives

nonisolated enum AIRole: String, Codable, Sendable {
    case system
    case user
    case assistant
    case tool
}

nonisolated struct AIMessage: Codable, Sendable, Identifiable, Equatable {
    var id: UUID
    var role: AIRole
    var content: String

    init(id: UUID = UUID(), role: AIRole, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }

    static func system(_ content: String) -> AIMessage { .init(role: .system, content: content) }
    static func user(_ content: String) -> AIMessage { .init(role: .user, content: content) }
    static func assistant(_ content: String) -> AIMessage { .init(role: .assistant, content: content) }
}

nonisolated struct AIModel: Codable, Sendable, Identifiable, Hashable {
    /// The provider-specific model identifier used in API calls.
    var id: String
    var displayName: String
    var contextWindow: Int?
    var ownedBy: String?

    init(id: String, displayName: String? = nil, contextWindow: Int? = nil, ownedBy: String? = nil) {
        self.id = id
        self.displayName = displayName ?? id
        self.contextWindow = contextWindow
        self.ownedBy = ownedBy
    }
}

/// Tunable generation parameters. Providers ignore options they do not support.
nonisolated struct ChatOptions: Sendable {
    var temperature: Double?
    var maxTokens: Int?
    var topP: Double?
    var stream: Bool

    init(temperature: Double? = 0.7, maxTokens: Int? = nil, topP: Double? = nil, stream: Bool = true) {
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.topP = topP
        self.stream = stream
    }

    static let `default` = ChatOptions()
}

/// A single incremental event emitted while streaming a completion.
nonisolated struct AIStreamEvent: Sendable {
    /// New visible answer text since the last event.
    var textDelta: String?
    /// New chain-of-thought text (reasoning models), when the provider exposes it.
    var reasoningDelta: String?
    /// Set on the final event, e.g. "stop", "length".
    var finishReason: String?

    init(textDelta: String? = nil, reasoningDelta: String? = nil, finishReason: String? = nil) {
        self.textDelta = textDelta
        self.reasoningDelta = reasoningDelta
        self.finishReason = finishReason
    }
}

// MARK: - Errors

nonisolated enum AIError: LocalizedError, Sendable {
    case missingAPIKey(AIProviderKind)
    case invalidURL(String)
    case invalidResponse
    case http(status: Int, body: String)
    case decoding(String)
    case network(String)
    case cancelled
    case notSupported(String)

    var errorDescription: String? {
        switch self {
        case let .missingAPIKey(kind):
            return "No API key configured for \(kind.displayName)."
        case let .invalidURL(url):
            return "Invalid endpoint URL: \(url)"
        case .invalidResponse:
            return "The provider returned an unexpected response."
        case let .http(status, body):
            let trimmed = body.count > 300 ? String(body.prefix(300)) + "…" : body
            return "Request failed (HTTP \(status)). \(trimmed)"
        case let .decoding(detail):
            return "Failed to decode the provider response. \(detail)"
        case let .network(detail):
            return "Network error: \(detail)"
        case .cancelled:
            return "The request was cancelled."
        case let .notSupported(detail):
            return detail
        }
    }
}
