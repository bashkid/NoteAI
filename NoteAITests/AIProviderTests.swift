//
//  AIProviderTests.swift
//  NoteAITests
//
//  Covers the provider catalog, factory, connection auth, request encoding,
//  SSE decoding, and end-to-end streaming through a mocked URLSession.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

struct AIProviderCatalogTests {

    @Test func catalogCoversEveryProviderKind() {
        let kinds = Set(AIProviderCatalog.all.map(\.kind))
        for kind in AIProviderKind.allCases {
            #expect(kinds.contains(kind), "Missing catalog entry for \(kind.rawValue)")
        }
    }

    @Test func descriptorLookupWorksForAllKinds() {
        for kind in AIProviderKind.allCases {
            let descriptor = AIProviderCatalog.descriptor(for: kind)
            #expect(descriptor.kind == kind)
        }
    }

    @Test func nonLocalProvidersHaveValidDefaultEndpoints() {
        for descriptor in AIProviderCatalog.all where !descriptor.defaultBaseURL.isEmpty {
            #expect(URL(string: descriptor.defaultBaseURL) != nil, "Bad URL for \(descriptor.kind.rawValue)")
        }
    }

    @Test func nvidiaUsesDocumentedEndpoint() {
        #expect(AIProviderCatalog.descriptor(for: .nvidia).defaultBaseURL == "https://integrate.api.nvidia.com/v1")
    }
}

struct AIProviderFactoryTests {

    @Test func throwsWhenRequiredKeyMissing() {
        #expect(throws: AIError.self) {
            _ = try AIProviderFactory.make(kind: .openAI, apiKey: nil)
        }
    }

    @Test func buildsLocalProviderWithoutKey() throws {
        let provider = try AIProviderFactory.make(kind: .ollama, apiKey: nil)
        #expect(provider.kind == .ollama)
    }

    @Test func buildsAnthropicEngineForAnthropicKind() throws {
        let provider = try AIProviderFactory.make(kind: .anthropic, apiKey: "sk-test")
        #expect(provider is AnthropicProvider)
    }

    @Test func buildsOpenAICompatibleForGroq() throws {
        let provider = try AIProviderFactory.make(kind: .groq, apiKey: "gsk-test")
        #expect(provider is OpenAICompatibleProvider)
    }

    @Test func throwsForCustomWithoutBaseURL() {
        #expect(throws: AIError.self) {
            _ = try AIProviderFactory.make(kind: .custom, apiKey: nil)
        }
    }
}

struct ProviderConnectionTests {

    @Test func bearerAuthSetsAuthorizationHeader() throws {
        let connection = ProviderConnection(
            kind: .openAI,
            baseURL: URL(string: "https://api.openai.com/v1")!,
            apiKey: "sk-123",
            authStyle: .bearer
        )
        let request = try connection.makeRequest(path: "chat/completions", method: "POST", body: Data("{}".utf8))
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-123")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test func headerAuthUsesNamedHeader() throws {
        let connection = ProviderConnection(
            kind: .anthropic,
            baseURL: URL(string: "https://api.anthropic.com")!,
            apiKey: "key",
            authStyle: .header("x-api-key"),
            extraHeaders: ["anthropic-version": "2023-06-01"]
        )
        let request = try connection.makeRequest(path: "v1/messages", method: "POST")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
    }

    @Test func additionalQueryItemsAreApplied() throws {
        let connection = ProviderConnection(
            kind: .azureOpenAI,
            baseURL: URL(string: "https://r.openai.azure.com/openai/deployments/gpt")!,
            apiKey: "k",
            authStyle: .header("api-key"),
            additionalQueryItems: [URLQueryItem(name: "api-version", value: "2024-10-21")]
        )
        let url = try connection.url(appending: "chat/completions")
        #expect(url.absoluteString.contains("api-version=2024-10-21"))
    }

    @Test func queryItemAuthAppendsKey() throws {
        let connection = ProviderConnection(
            kind: .gemini,
            baseURL: URL(string: "https://example.com")!,
            apiKey: "secret",
            authStyle: .queryItem("key")
        )
        let url = try connection.url(appending: "models")
        #expect(url.absoluteString.contains("key=secret"))
    }
}

struct OpenAIEncodingTests {

    @Test func requestEncodesModelAndMessages() throws {
        let data = try OpenAICompatibleProvider.encodeRequest(
            messages: [.system("Be brief"), .user("Hello")],
            model: "gpt-test",
            options: .default,
            stream: true
        )
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["model"] as? String == "gpt-test")
        #expect(json["stream"] as? Bool == true)
        let messages = try #require(json["messages"] as? [[String: Any]])
        #expect(messages.count == 2)
        #expect(messages.first?["role"] as? String == "system")
    }

    @Test func decodeChunkExtractsContentAndReasoning() {
        let chunk = OpenAICompatibleProvider.decodeChunk(#"{"choices":[{"delta":{"content":"Hi","reasoning_content":"think"}}]}"#)
        #expect(chunk?.textDelta == "Hi")
        #expect(chunk?.reasoningDelta == "think")
    }

    @Test func decodeChunkHandlesFinishReason() {
        let chunk = OpenAICompatibleProvider.decodeChunk(#"{"choices":[{"delta":{},"finish_reason":"stop"}]}"#)
        #expect(chunk?.finishReason == "stop")
    }
}

struct AnthropicEncodingTests {

    @Test func requestLiftsSystemAndRequiresMaxTokens() throws {
        let data = try AnthropicProvider.encodeRequest(
            messages: [.system("You are helpful"), .user("Hi")],
            model: "claude-test",
            options: ChatOptions(maxTokens: nil),
            defaultMaxTokens: 4096
        )
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["system"] as? String == "You are helpful")
        #expect(json["max_tokens"] as? Int == 4096)
        let messages = try #require(json["messages"] as? [[String: Any]])
        #expect(messages.count == 1)
        #expect(messages.first?["role"] as? String == "user")
    }

    @Test func decodeTextDelta() {
        let event = AnthropicProvider.decodeEvent(#"{"type":"content_block_delta","delta":{"type":"text_delta","text":"Hello"}}"#)
        #expect(event?.textDelta == "Hello")
    }

    @Test func decodeThinkingDelta() {
        let event = AnthropicProvider.decodeEvent(#"{"type":"content_block_delta","delta":{"type":"thinking_delta","thinking":"hmm"}}"#)
        #expect(event?.reasoningDelta == "hmm")
    }

    @Test func decodeStopReason() {
        let event = AnthropicProvider.decodeEvent(#"{"type":"message_delta","delta":{"stop_reason":"end_turn"}}"#)
        #expect(event?.finishReason == "end_turn")
    }
}

/// Serialized because these share `MockURLProtocol.responder` (global state).
/// Running them in parallel would let one test's stubbed response leak into another.
@Suite(.serialized)
struct ProviderStreamingTests {

    @Test func openAICompatibleStreamsAggregatedText() async throws {
        MockURLProtocol.responder = { _ in
            let body = """
            data: {"choices":[{"delta":{"content":"Hello"}}]}

            data: {"choices":[{"delta":{"content":" world"}}]}

            data: [DONE]

            """
            return MockURLProtocol.ok(body, contentType: "text/event-stream")
        }
        defer { MockURLProtocol.responder = nil }

        let connection = ProviderConnection(
            kind: .openAI,
            baseURL: URL(string: "https://example.com/v1")!,
            apiKey: "sk",
            authStyle: .bearer
        )
        let provider = OpenAICompatibleProvider(connection: connection, session: MockURLProtocol.makeSession())
        let output = try await provider.complete(messages: [.user("hi")], model: "gpt-test")
        #expect(output == "Hello world")
    }

    @Test func availableModelsDecodesList() async throws {
        MockURLProtocol.responder = { _ in
            MockURLProtocol.ok(#"{"data":[{"id":"model-b","owned_by":"org"},{"id":"model-a"}]}"#)
        }
        defer { MockURLProtocol.responder = nil }

        let connection = ProviderConnection(
            kind: .openAI,
            baseURL: URL(string: "https://example.com/v1")!,
            apiKey: "sk",
            authStyle: .bearer
        )
        let provider = OpenAICompatibleProvider(connection: connection, session: MockURLProtocol.makeSession())
        let models = try await provider.availableModels()
        #expect(models.map(\.id) == ["model-a", "model-b"]) // sorted
    }

    @Test func httpErrorSurfacesAsAIError() async throws {
        MockURLProtocol.responder = { _ in MockURLProtocol.status(401, body: "unauthorized") }
        defer { MockURLProtocol.responder = nil }

        let connection = ProviderConnection(
            kind: .openAI,
            baseURL: URL(string: "https://example.com/v1")!,
            apiKey: "sk",
            authStyle: .bearer
        )
        let provider = OpenAICompatibleProvider(connection: connection, session: MockURLProtocol.makeSession())
        await #expect(throws: AIError.self) {
            _ = try await provider.complete(messages: [.user("hi")], model: "gpt-test")
        }
    }

    @Test func audioTranscriptionParsesTextResponse() async throws {
        MockURLProtocol.responder = { _ in
            MockURLProtocol.ok(#"{"text":"hello from whisper"}"#)
        }
        defer { MockURLProtocol.responder = nil }

        let connection = ProviderConnection(
            kind: .openAI,
            baseURL: URL(string: "https://example.com/v1")!,
            apiKey: "sk",
            authStyle: .bearer
        )
        let provider = OpenAICompatibleProvider(connection: connection, session: MockURLProtocol.makeSession())
        let text = try await provider.transcribeAudio(data: Data([0x1, 0x2]), filename: "rec.m4a", model: "whisper-1", language: nil)
        #expect(text == "hello from whisper")
    }

    @MainActor
    @Test func configServiceRefreshCachesDiscoveredModels() async throws {
        MockURLProtocol.responder = { _ in
            MockURLProtocol.ok(#"{"data":[{"id":"gpt-a"},{"id":"gpt-b"}]}"#)
        }
        defer { MockURLProtocol.responder = nil }

        let container = PersistenceController.makeInMemoryContainer()
        let keys = APIKeyStore(store: InMemorySecretStore())
        let service = AIConfigurationService(context: container.mainContext, apiKeys: keys, session: MockURLProtocol.makeSession())
        try service.setAPIKey("sk", for: .openAI)

        let models = try await service.refreshModels(for: .openAI)
        #expect(models.map(\.id) == ["gpt-a", "gpt-b"])
        #expect(service.cachedModels(for: .openAI).map(\.id) == ["gpt-a", "gpt-b"])
    }
}
