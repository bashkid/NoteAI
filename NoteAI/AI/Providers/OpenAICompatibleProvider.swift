//
//  OpenAICompatibleProvider.swift
//  NoteAI
//
//  Implements the widely-adopted OpenAI REST shape (`/chat/completions`,
//  `/models`) with Server-Sent-Events streaming. By varying the base URL and
//  auth style this one engine drives the majority of supported providers.
//

import Foundation

nonisolated final class OpenAICompatibleProvider: AIProvider, AudioTranscribing {
    let kind: AIProviderKind
    private let connection: ProviderConnection
    private let session: URLSession

    init(connection: ProviderConnection, session: URLSession = .shared) {
        self.kind = connection.kind
        self.connection = connection
        self.session = session
    }

    // MARK: Model discovery

    func availableModels() async throws -> [AIModel] {
        let request = try connection.makeRequest(path: "models", method: "GET")
        let (data, response) = try await session.data(for: request)
        try HTTPSupport.validate(response, data: data)
        do {
            let dto = try JSONDecoder().decode(ModelsResponse.self, from: data)
            return dto.data
                .map { AIModel(id: $0.id, ownedBy: $0.owned_by) }
                .sorted { $0.id < $1.id }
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
            let task = Task { [connection, session] in
                do {
                    let body = try Self.encodeRequest(messages: messages, model: model, options: options, stream: true)
                    let request = try connection.makeRequest(path: "chat/completions", method: "POST", body: body)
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
                        if payload == "[DONE]" { break }

                        guard let chunk = Self.decodeChunk(payload) else { continue }
                        let event = AIStreamEvent(
                            textDelta: chunk.textDelta,
                            reasoningDelta: chunk.reasoningDelta,
                            finishReason: chunk.finishReason
                        )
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

    // MARK: Audio transcription

    func transcribeAudio(data: Data, filename: String, model: String, language: String?) async throws -> String {
        let boundary = "NoteAIBoundary-\(UUID().uuidString)"
        var body = Data()

        func appendField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }

        appendField("model", model)
        appendField("response_format", "json")
        if let language, !language.isEmpty { appendField("language", language) }

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(Self.mimeType(for: filename))\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        // Build with no JSON content-type, then set the multipart type.
        var request = try connection.makeRequest(path: "audio/transcriptions", method: "POST")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let (responseData, response) = try await session.data(for: request)
        try HTTPSupport.validate(response, data: responseData)
        do {
            return try JSONDecoder().decode(TranscriptionResponse.self, from: responseData).text
        } catch {
            // Some servers return raw text.
            if let text = String(data: responseData, encoding: .utf8) { return text }
            throw AIError.decoding(String(describing: error))
        }
    }

    private static func mimeType(for filename: String) -> String {
        switch (filename as NSString).pathExtension.lowercased() {
        case "m4a", "mp4": return "audio/m4a"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "caf": return "audio/x-caf"
        default: return "application/octet-stream"
        }
    }

    // MARK: Encoding / decoding

    static func encodeRequest(messages: [AIMessage], model: String, options: ChatOptions, stream: Bool) throws -> Data {
        let payload = ChatRequest(
            model: model,
            messages: messages.map { RequestMessage(role: $0.role.rawValue, content: $0.content) },
            stream: stream,
            temperature: options.temperature,
            max_tokens: options.maxTokens,
            top_p: options.topP
        )
        do {
            return try JSONEncoder().encode(payload)
        } catch {
            throw AIError.decoding("Failed to encode request: \(error)")
        }
    }

    /// Extracted deltas from one streamed chunk.
    struct ParsedChunk { var textDelta: String?; var reasoningDelta: String?; var finishReason: String? }

    static func decodeChunk(_ payload: String) -> ParsedChunk? {
        guard let data = payload.data(using: .utf8) else { return nil }
        guard let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data) else { return nil }
        guard let choice = chunk.choices.first else { return nil }
        return ParsedChunk(
            textDelta: choice.delta?.content,
            reasoningDelta: choice.delta?.reasoning_content ?? choice.delta?.reasoning,
            finishReason: choice.finish_reason
        )
    }

    // MARK: DTOs

    private struct TranscriptionResponse: Decodable { let text: String }

    private struct ChatRequest: Encodable {
        let model: String
        let messages: [RequestMessage]
        let stream: Bool
        let temperature: Double?
        let max_tokens: Int?
        let top_p: Double?
    }

    private struct RequestMessage: Encodable {
        let role: String
        let content: String
    }

    private struct StreamChunk: Decodable {
        let choices: [Choice]
        struct Choice: Decodable {
            let delta: Delta?
            let finish_reason: String?
        }
        struct Delta: Decodable {
            let content: String?
            let reasoning_content: String?
            let reasoning: String?
        }
    }

    private struct ModelsResponse: Decodable {
        let data: [ModelDTO]
        struct ModelDTO: Decodable {
            let id: String
            let owned_by: String?
        }
    }
}
