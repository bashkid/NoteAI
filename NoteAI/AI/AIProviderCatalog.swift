//
//  AIProviderCatalog.swift
//  NoteAI
//
//  Static metadata describing how to reach every supported provider: default
//  endpoint, auth style, which engine drives it, and capability hints. This is
//  the single source of truth the factory and Settings UI read from.
//

import Foundation

/// Which concrete engine implements a provider.
nonisolated enum ProviderEngine: Sendable {
    case openAICompatible
    case anthropic
}

nonisolated struct AIProviderDescriptor: Sendable, Identifiable {
    let kind: AIProviderKind
    /// Default base URL. Empty means the user must supply one (custom/Azure).
    let defaultBaseURL: String
    let authStyle: AuthStyle
    let engine: ProviderEngine
    /// Whether `/models`-style discovery is supported.
    let supportsModelDiscovery: Bool
    /// Whether an API key is required (false for local Ollama / LM Studio).
    let requiresAPIKey: Bool
    /// Runs on the user's machine / LAN.
    let isLocal: Bool
    /// User can override the endpoint.
    let allowsCustomEndpoint: Bool
    let notes: String

    var id: AIProviderKind { kind }
    var displayName: String { kind.displayName }
}

nonisolated enum AIProviderCatalog {
    /// Descriptors for every provider, keyed by kind.
    static let all: [AIProviderDescriptor] = [
        .init(kind: .openAI, defaultBaseURL: "https://api.openai.com/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "OpenAI chat completions."),

        .init(kind: .anthropic, defaultBaseURL: "https://api.anthropic.com",
              authStyle: .header("x-api-key"), engine: .anthropic,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Anthropic Messages API."),

        .init(kind: .gemini, defaultBaseURL: "https://generativelanguage.googleapis.com/v1beta/openai",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Gemini via OpenAI-compatible endpoint."),

        .init(kind: .nvidia, defaultBaseURL: "https://integrate.api.nvidia.com/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "NVIDIA Developer API. Streaming + reasoning models."),

        .init(kind: .groq, defaultBaseURL: "https://api.groq.com/openai/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Groq low-latency inference."),

        .init(kind: .openRouter, defaultBaseURL: "https://openrouter.ai/api/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Aggregator across many models."),

        .init(kind: .deepSeek, defaultBaseURL: "https://api.deepseek.com",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "DeepSeek chat + reasoner."),

        .init(kind: .mistral, defaultBaseURL: "https://api.mistral.ai/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Mistral La Plateforme."),

        .init(kind: .together, defaultBaseURL: "https://api.together.xyz/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Together AI."),

        .init(kind: .fireworks, defaultBaseURL: "https://api.fireworks.ai/inference/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Fireworks AI."),

        .init(kind: .perplexity, defaultBaseURL: "https://api.perplexity.ai",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: false, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Perplexity Sonar. No model listing endpoint."),

        .init(kind: .cohere, defaultBaseURL: "https://api.cohere.ai/compatibility/v1",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: false, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true, notes: "Cohere OpenAI-compatibility layer."),

        .init(kind: .azureOpenAI, defaultBaseURL: "",
              authStyle: .header("api-key"), engine: .openAICompatible,
              supportsModelDiscovery: false, requiresAPIKey: true, isLocal: false,
              allowsCustomEndpoint: true,
              notes: "Set base to https://<resource>.openai.azure.com/openai/deployments/<deployment>. api-version added automatically."),

        .init(kind: .ollama, defaultBaseURL: "http://localhost:11434/v1",
              authStyle: .none, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: false, isLocal: true,
              allowsCustomEndpoint: true, notes: "Local Ollama, OpenAI-compatible mode."),

        .init(kind: .lmStudio, defaultBaseURL: "http://localhost:1234/v1",
              authStyle: .none, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: false, isLocal: true,
              allowsCustomEndpoint: true, notes: "Local LM Studio server."),

        .init(kind: .custom, defaultBaseURL: "",
              authStyle: .bearer, engine: .openAICompatible,
              supportsModelDiscovery: true, requiresAPIKey: false, isLocal: false,
              allowsCustomEndpoint: true, notes: "Any OpenAI-compatible endpoint."),
    ]

    private static let byKind: [AIProviderKind: AIProviderDescriptor] = {
        Dictionary(uniqueKeysWithValues: all.map { ($0.kind, $0) })
    }()

    static func descriptor(for kind: AIProviderKind) -> AIProviderDescriptor {
        // Every kind is present in `all`; the force is safe and covered by tests.
        byKind[kind]!
    }

    /// Default Azure API version applied when none is configured.
    static let azureAPIVersion = "2024-10-21"
}
