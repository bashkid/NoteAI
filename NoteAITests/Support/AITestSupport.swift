//
//  AITestSupport.swift
//  NoteAITests
//
//  Shared helpers for AI + security tests: a stub URLProtocol and an in-memory
//  secret store.
//

import Foundation
@testable import NoteAI

/// A `URLProtocol` that returns canned responses so provider networking can be
/// tested without hitting the network.
final class MockURLProtocol: URLProtocol {
    /// Produces a response + body for a given request.
    nonisolated(unsafe) static var responder: (@Sendable (URLRequest) -> (HTTPURLResponse, Data))?

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    static func ok(_ body: String, url: URL = URL(string: "https://example.com")!, contentType: String = "application/json") -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": contentType])!
        return (response, Data(body.utf8))
    }

    static func status(_ code: Int, body: String = "", url: URL = URL(string: "https://example.com")!) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
        return (response, Data(body.utf8))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let responder = MockURLProtocol.responder else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        let (response, data) = responder(request)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// A deterministic embedder for testing the vector index without the on-device
/// NL model. Embeds text as bag-of-words counts over a fixed vocabulary.
final class StubEmbedder: EmbeddingServiceProtocol, @unchecked Sendable {
    private let vocabulary = ["apple", "banana", "cloud", "dog", "note", "meeting"]
    var isAvailable: Bool { true }

    func embed(_ text: String) -> [Float]? {
        let lower = text.lowercased()
        let vector = vocabulary.map { word -> Float in
            Float(lower.components(separatedBy: word).count - 1)
        }
        return vector.contains(where: { $0 > 0 }) ? vector : [0, 0, 0, 0, 0, 0.0001]
    }
}

/// A `SecretStoring` implementation kept entirely in memory for deterministic tests.
final class InMemorySecretStore: SecretStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: String] = [:]

    func setSecret(_ value: String?, for account: String) throws {
        lock.lock(); defer { lock.unlock() }
        if let value { storage[account] = value } else { storage[account] = nil }
    }

    func secret(for account: String) throws -> String? {
        lock.lock(); defer { lock.unlock() }
        return storage[account]
    }

    func removeSecret(for account: String) throws {
        lock.lock(); defer { lock.unlock() }
        storage[account] = nil
    }
}
