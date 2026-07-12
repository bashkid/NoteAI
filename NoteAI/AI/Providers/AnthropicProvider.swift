//
//  AnthropicProvider.swift
//  NoteAI
//
//  Anthropic Messages API (`/v1/messages`). Differs from the OpenAI shape:
//  `system` is a top-level parameter, `max_tokens` is required, roles are only
//  user/assistant, and streaming uses typed SSE events.
//

import Foundation

nonisolated final class AnthropicProvider: AIProvider {
    let kind: AIProviderKind = .anthropic
    private let connection: ProviderConnection
    private let session: URLSession
    private let defaultMaxTokens: Int

    init(connection: ProviderConnection, session: URLSession = .shared, defaultMaxTokens: Int = 4096) {
        self.connection = connection
        self.session = session
        self.defaultMaxTokens = defaultMaxTokens
    }

    // MARK: Model discovery

    func availableModels() async throws -> [AIModel] {
        let request = try connection.makeRequest(path: "v1/models", method: "GET")
        let (data, response) = try await session.data(for: request)
        try HTTPSupport.validate(response, data: data)
        do {
            let dto = try JSONDecoder().decode(ModelsResponse.self, from: data)
            return dto.data.map { AIModel(id: $0.id, displayName: $0.display_name) }
        } catch {
            throw AIError.decoding(String(describing: error))
        }
    }

    // MARK: Streaming chat

    func streamChat(
        messages: [AIMessage],
        model: String,
        options: ChatOptions
    ) -> AsyncThrowingStream<AIStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [connection, session, defaultMaxTokens] in
                do {
                    let body = try Self.encodeRequest(
                        messages: messages,
                        model: model,
                        options: options,
                        defaultMaxTokens: defaultMaxTokens
                    )
                    let request = try connection.makeRequest(path: "v1/messages", method: "POST", body: body)
                    let (bytes, response) = try await session.bytes(for: request)

                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        var errorText = ""
                        for try await line in bytes.lines {
                            errorText += line
                            if errorText.count > 4096 { break }
                        }
                        throw AIError.http(status: http.statusCode, body: errorText)
                    }

                    for try await line in bytes.lines {
                        try Task.checkCancellation()
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty { continue }

                        guard let event = Self.decodeEvent(payload) else { continue }
                        if event.textDelta != nil || event.reasoningDelta != nil || event.finishReason != nil {
                            continuation.yield(event)
                        }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: AIError.cancelled)
                } catch let error as AIError {
                    continuation.finish(throwing: error)
                } catch let error as URLError where error.code == .cancelled {
                    continuation.finish(throwing: AIError.cancelled)
                } catch let error as URLError {
                    continuation.finish(throwing: AIError.network(error.localizedDescription))
                } catch {
                    continuation.finish(throwing: AIError.network(error.localizedDescription))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Encoding / decoding

    static func encodeRequest(
        messages: [AIMessage],
        model: String,
        options: ChatOptions,
        defaultMaxTokens: Int
    ) throws -> Data {
        // Anthropic carries system prompts as a top-level field; conversational
        // roles must alternate user/assistant.
        let systemText = messages
            .filter { $0.role == .system }
            .map(\.content)
            .joined(separator: "\n\n")

        let turns = messages
            .filter { $0.role == .user || $0.role == .assistant }
            .map { RequestMessage(role: $0.role.rawValue, content: $0.content) }

        let payload = MessagesRequest(
            model: model,
            messages: turns,
            system: systemText.isEmpty ? nil : systemText,
            max_tokens: options.maxTokens ?? defaultMaxTokens,
            stream: true,
            temperature: options.temperature,
            top_p: options.topP
        )
        do {
            return try JSONEncoder().encode(payload)
        } catch {
            throw AIError.decoding("Failed to encode request: \(error)")
        }
    }

    static func decodeEvent(_ payload: String) -> AIStreamEvent? {
        guard let data = payload.data(using: .utf8) else { return nil }
        guard let event = try? JSONDecoder().decode(StreamEvent.self, from: data) else { return nil }
        switch event.type {
        case "content_block_delta":
            if event.delta?.type == "thinking_delta" {
                return AIStreamEvent(reasoningDelta: event.delta?.thinking)
            }
            return AIStreamEvent(textDelta: event.delta?.text)
        case "message_delta":
            if let reason = event.delta?.stop_reason {
                return AIStreamEvent(finishReason: reason)
            }
            return nil
        default:
            return nil
        }
    }

    // MARK: DTOs

    private struct MessagesRequest: Encodable {
        let model: String
        let messages: [RequestMessage]
        let system: String?
        let max_tokens: Int
        let stream: Bool
        let temperature: Double?
        let top_p: Double?
    }

    private struct RequestMessage: Encodable {
        let role: String
        let content: String
    }

    private struct StreamEvent: Decodable {
        let type: String
        let delta: Delta?
        struct Delta: Decodable {
            let type: String?
            let text: String?
            let thinking: String?
            let stop_reason: String?
        }
    }

    private struct ModelsResponse: Decodable {
        let data: [ModelDTO]
        struct ModelDTO: Decodable {
            let id: String
            let display_name: String?
        }
    }
}
