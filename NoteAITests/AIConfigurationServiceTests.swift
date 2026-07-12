//
//  AIConfigurationServiceTests.swift
//  NoteAITests
//
//  Exercises provider enable/endpoint state, model-role routing, and provider
//  resolution against an in-memory store.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

@MainActor
struct AIConfigurationServiceTests {

    private func makeService() -> AIConfigurationService {
        let container = PersistenceController.makeInMemoryContainer()
        let keys = APIKeyStore(store: InMemorySecretStore())
        return AIConfigurationService(context: container.mainContext, apiKeys: keys, session: MockURLProtocol.makeSession())
    }

    @Test func enablingProviderPersists() {
        let service = makeService()
        #expect(!service.isEnabled(.openAI))
        service.setEnabled(true, for: .openAI)
        #expect(service.isEnabled(.openAI))
        #expect(service.enabledProviderKinds.contains(.openAI))
    }

    @Test func customBaseURLOverridesDefault() {
        let service = makeService()
        #expect(service.resolvedBaseURL(for: .openAI) == "https://api.openai.com/v1")
        service.setCustomBaseURL("https://proxy.internal/v1", for: .openAI)
        #expect(service.resolvedBaseURL(for: .openAI) == "https://proxy.internal/v1")
    }

    @Test func apiKeyStoredAndDetected() throws {
        let service = makeService()
        #expect(!service.hasAPIKey(for: .openAI))
        try service.setAPIKey("sk-abc", for: .openAI)
        #expect(service.hasAPIKey(for: .openAI))
        #expect(try service.apiKey(for: .openAI) == "sk-abc")
    }

    @Test func assignmentRoundTrips() {
        let service = makeService()
        #expect(service.assignment(for: .coding) == nil)
        service.setAssignment(role: .coding, kind: .anthropic, modelID: "claude-code")
        let assignment = service.assignment(for: .coding)
        #expect(assignment?.kind == .anthropic)
        #expect(assignment?.modelID == "claude-code")

        // Reassigning updates in place rather than duplicating.
        service.setAssignment(role: .coding, kind: .groq, modelID: "llama")
        #expect(service.assignment(for: .coding)?.kind == .groq)
    }

    @Test func resolveRoleBuildsProviderAndModel() throws {
        let service = makeService()
        try service.setAPIKey("sk-abc", for: .openAI)
        service.setAssignment(role: .writing, kind: .openAI, modelID: "gpt-writer")

        let resolved = try service.resolve(role: .writing)
        #expect(resolved.model == "gpt-writer")
        #expect(resolved.provider.kind == .openAI)
    }

    @Test func resolveThrowsWhenNoAssignment() {
        let service = makeService()
        #expect(throws: AIError.self) {
            _ = try service.resolve(role: .translation)
        }
    }

    // Networking-backed refresh lives in the serialized `ProviderStreamingTests`
    // suite to avoid racing on the shared `MockURLProtocol.responder`.

    @Test func refreshModelsThrowsForUnsupportedDiscovery() async {
        let service = makeService()
        try? service.setAPIKey("sk", for: .perplexity)
        await #expect(throws: AIError.self) {
            _ = try await service.refreshModels(for: .perplexity)
        }
    }
}
