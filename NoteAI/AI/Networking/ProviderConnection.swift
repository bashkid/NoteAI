//
//  ProviderConnection.swift
//  NoteAI
//
//  Describes how to reach and authenticate against a provider endpoint, plus
//  shared helpers for building authorized requests and validating responses.
//

import Foundation

/// How a provider expects credentials to be presented.
nonisolated enum AuthStyle: Sendable, Equatable {
    /// `Authorization: Bearer <key>` (OpenAI, NVIDIA, Groq, most others).
    case bearer
    /// A custom header carrying the raw key (e.g. Anthropic `x-api-key`, Azure `api-key`).
    case header(String)
    /// A URL query item carrying the key (e.g. Gemini `?key=`).
    case queryItem(String)
    /// No credentials required (local Ollama / LM Studio).
    case none
}

/// A fully-resolved connection to a provider endpoint.
nonisolated struct ProviderConnection: Sendable {
    var kind: AIProviderKind
    var baseURL: URL
    var apiKey: String?
    var authStyle: AuthStyle
    var extraHeaders: [String: String]
    /// Query items applied to every request (e.g. Azure `api-version`).
    var additionalQueryItems: [URLQueryItem]

    init(
        kind: AIProviderKind,
        baseURL: URL,
        apiKey: String?,
        authStyle: AuthStyle,
        extraHeaders: [String: String] = [:],
        additionalQueryItems: [URLQueryItem] = []
    ) {
        self.kind = kind
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.authStyle = authStyle
        self.extraHeaders = extraHeaders
        self.additionalQueryItems = additionalQueryItems
    }

    /// Resolve a path relative to `baseURL`, applying fixed query items plus
    /// query-item auth when the provider authenticates that way.
    func url(appending path: String) throws -> URL {
        let base = baseURL.appending(path: path)
        var items = additionalQueryItems
        if case let .queryItem(name) = authStyle, let apiKey {
            items.append(URLQueryItem(name: name, value: apiKey))
        }
        guard !items.isEmpty else { return base }

        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw AIError.invalidURL(base.absoluteString)
        }
        components.queryItems = (components.queryItems ?? []) + items
        guard let composed = components.url else {
            throw AIError.invalidURL(base.absoluteString)
        }
        return composed
    }

    /// Build a request with the correct auth + content headers applied.
    func makeRequest(path: String, method: String, body: Data? = nil) throws -> URLRequest {
        var request = URLRequest(url: try url(appending: path))
        request.httpMethod = method
        request.httpBody = body
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        switch authStyle {
        case .bearer:
            if let apiKey { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        case let .header(name):
            if let apiKey { request.setValue(apiKey, forHTTPHeaderField: name) }
        case .queryItem, .none:
            break
        }

        for (key, value) in extraHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }
        return request
    }
}

nonisolated enum HTTPSupport {
    /// Validate an HTTP response, throwing `AIError.http` for non-2xx statuses.
    static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AIError.http(status: http.statusCode, body: body)
        }
    }

    static func validateStatus(_ response: URLResponse, bodyForError: @autoclosure () -> String = "") throws {
        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw AIError.http(status: http.statusCode, body: bodyForError())
        }
    }
}
