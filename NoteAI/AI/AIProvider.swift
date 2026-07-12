//
//  AIProvider.swift
//  NoteAI
//
//  The generic contract every AI backend implements. Consumers (AI actions,
//  chat, RAG) depend only on this protocol, never on a concrete provider.
//

import Foundation

nonisolated protocol AIProvider: Sendable {
    var kind: AIProviderKind { get }

    /// Dynamically discovered models. Providers that cannot enumerate models
    /// should throw `AIError.notSupported` so callers can fall back to manual entry.
    func availableModels() async throws -> [AIModel]

    /// Stream a chat completion token-by-token.
    func streamChat(
        messages: [AIMessage],
        model: String,
        options: ChatOptions
    ) -> AsyncThrowingStream<AIStreamEvent, Error>
}

extension AIProvider {
    /// Convenience: run a completion and return the full text once finished.
    /// Built on top of streaming so every provider gets it for free.
    func complete(
        messages: [AIMessage],
        model: String,
        options: ChatOptions = .default
    ) async throws -> String {
        var output = ""
        for try await event in streamChat(messages: messages, model: model, options: options) {
            if let delta = event.textDelta { output += delta }
        }
        return output
    }
}
