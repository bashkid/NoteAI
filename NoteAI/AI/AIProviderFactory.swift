//
//  AIProviderFactory.swift
//  NoteAI
//
//  Builds a concrete `AIProvider` from a catalog descriptor plus a resolved
//  endpoint and API key. The rest of the app never instantiates providers directly.
//

import Foundation

nonisolated enum AIProviderFactory {
    /// Construct a provider for `kind`.
    /// - Parameters:
    ///   - baseURLOverride: user-configured endpoint; falls back to the catalog default.
    ///   - apiKey: credential from the Keychain (may be nil for local providers).
    ///   - session: injectable for testing.
    static func make(
        kind: AIProviderKind,
        baseURLOverride: String? = nil,
        apiKey: String?,
        session: URLSession = .shared
    ) throws -> any AIProvider {
        let descriptor = AIProviderCatalog.descriptor(for: kind)

        let rawBase = (baseURLOverride?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? descriptor.defaultBaseURL

        guard !rawBase.isEmpty, let baseURL = URL(string: rawBase) else {
            throw AIError.invalidURL(rawBase)
        }

        if descriptor.requiresAPIKey && (apiKey?.isEmpty ?? true) {
            throw AIError.missingAPIKey(kind)
        }

        var extraQuery: [URLQueryItem] = []
        if kind == .azureOpenAI {
            extraQuery.append(URLQueryItem(name: "api-version", value: AIProviderCatalog.azureAPIVersion))
        }

        var extraHeaders: [String: String] = [:]
        if kind == .anthropic {
            extraHeaders["anthropic-version"] = "2023-06-01"
        }

        let connection = ProviderConnection(
            kind: kind,
            baseURL: baseURL,
            apiKey: apiKey,
            authStyle: descriptor.authStyle,
            extraHeaders: extraHeaders,
            additionalQueryItems: extraQuery
        )

        switch descriptor.engine {
        case .anthropic:
            return AnthropicProvider(connection: connection, session: session)
        case .openAICompatible:
            return OpenAICompatibleProvider(connection: connection, session: session)
        }
    }
}
