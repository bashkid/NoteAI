//
//  RAGTests.swift
//  NoteAITests
//
//  Covers text chunking, embedding math, and semantic indexing/retrieval with a
//  deterministic stub embedder.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

struct TextChunkerTests {

    @Test func emptyTextYieldsNoChunks() {
        #expect(TextChunker.chunks(from: "").isEmpty)
    }

    @Test func shortTextIsSingleChunk() {
        #expect(TextChunker.chunks(from: "one two three", targetSize: 100) == ["one two three"])
    }

    @Test func longParagraphsSplitByTargetSize() {
        let chunks = TextChunker.chunks(from: "Alpha\nBeta", targetSize: 4)
        #expect(chunks.count == 2)
        #expect(chunks.contains("Alpha"))
        #expect(chunks.contains("Beta"))
    }
}

struct EmbeddingMathTests {

    @Test func dataRoundTripsFloats() {
        let vector: [Float] = [1, 2, 3.5, -4]
        let restored = EmbeddingMath.floats(from: EmbeddingMath.data(from: vector))
        #expect(restored == vector)
    }

    @Test func cosineOfIdenticalVectorsIsOne() {
        let v: [Float] = [1, 2, 3]
        #expect(abs(EmbeddingMath.cosineSimilarity(v, v) - 1) < 0.0001)
    }

    @Test func cosineOfOrthogonalVectorsIsZero() {
        #expect(EmbeddingMath.cosineSimilarity([1, 0], [0, 1]) == 0)
    }
}

@MainActor
struct SemanticIndexServiceTests {

    private func makeService() -> (SemanticIndexService, ModelContext) {
        let container = PersistenceController.makeInMemoryContainer()
        let service = SemanticIndexService(context: container.mainContext, embedder: StubEmbedder())
        return (service, container.mainContext)
    }

    @Test func indexingThenSearchingReturnsRelevantChunk() {
        let (service, context) = makeService()
        let note = Note(content: "The apple is red.\nThe banana is yellow.")
        context.insert(note)

        service.index(note)
        let matches = service.search(query: "apple", limit: 5)

        #expect(!matches.isEmpty)
        #expect(matches.first?.text.localizedCaseInsensitiveContains("apple") == true)
    }

    @Test func searchCanScopeToSpecificNotes() {
        let (service, context) = makeService()
        let appleNote = Note(content: "apple orchard notes")
        let dogNote = Note(content: "dog park meeting")
        context.insert(appleNote)
        context.insert(dogNote)
        service.index(appleNote)
        service.index(dogNote)

        let matches = service.search(query: "dog", in: [dogNote.id], limit: 5)
        #expect(matches.allSatisfy { $0.noteID == dogNote.id })
        #expect(!matches.isEmpty)
    }

    @Test func reindexingReplacesStaleChunks() {
        let (service, context) = makeService()
        let note = Note(content: "apple")
        context.insert(note)
        service.index(note)

        note.content = "banana"
        note.updatedAt = .now.addingTimeInterval(10)
        service.ensureIndexed([note])

        let appleMatches = service.search(query: "apple", limit: 5).filter { $0.score > 0 }
        let bananaMatches = service.search(query: "banana", limit: 5).filter { $0.score > 0 }
        #expect(appleMatches.isEmpty)
        #expect(!bananaMatches.isEmpty)
    }
}
