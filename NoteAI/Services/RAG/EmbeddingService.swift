//
//  EmbeddingService.swift
//  NoteAI
//
//  On-device text embeddings via Apple's NaturalLanguage framework. No network,
//  no data leaves the device — embeddings power local semantic search / RAG.
//

import Foundation
import NaturalLanguage

nonisolated protocol EmbeddingServiceProtocol: Sendable {
    var isAvailable: Bool { get }
    func embed(_ text: String) -> [Float]?
}

nonisolated final class NLEmbeddingService: EmbeddingServiceProtocol, @unchecked Sendable {
    private let embedding: NLEmbedding?

    init(language: NLLanguage = .english) {
        self.embedding = NLEmbedding.sentenceEmbedding(for: language)
    }

    var isAvailable: Bool { embedding != nil }

    func embed(_ text: String) -> [Float]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let embedding, let vector = embedding.vector(for: trimmed) else {
            return nil
        }
        return vector.map(Float.init)
    }
}

/// Vector math + serialization for embeddings.
nonisolated enum EmbeddingMath {
    static func data(from vector: [Float]) -> Data {
        vector.withUnsafeBufferPointer { Data(buffer: $0) }
    }

    static func floats(from data: Data) -> [Float] {
        let count = data.count / MemoryLayout<Float>.stride
        guard count > 0 else { return [] }
        return data.withUnsafeBytes { raw in
            Array(raw.bindMemory(to: Float.self).prefix(count))
        }
    }

    /// Cosine similarity in [-1, 1]. Returns 0 for degenerate inputs.
    static func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Float = 0, normA: Float = 0, normB: Float = 0
        for i in 0..<a.count {
            dot += a[i] * b[i]
            normA += a[i] * a[i]
            normB += b[i] * b[i]
        }
        let denom = (normA.squareRoot() * normB.squareRoot())
        return denom > 0 ? dot / denom : 0
    }
}
