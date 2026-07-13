//
//  SemanticIndexService.swift
//  NoteAI
//
//  Builds and queries the local vector index. Notes are chunked and embedded
//  on-device; retrieval scores chunks by cosine similarity to a query embedding.
//  This is the retrieval seam behind AI Chat context and semantic search.
//

import Foundation
import SwiftData
import os

@MainActor
final class SemanticIndexService {
    private let context: ModelContext
    private let embedder: any EmbeddingServiceProtocol

    init(context: ModelContext, embedder: any EmbeddingServiceProtocol) {
        self.context = context
        self.embedder = embedder
    }

    var isAvailable: Bool { embedder.isAvailable }

    // MARK: Indexing

    /// (Re)index a single note: replace its chunks with freshly embedded ones.
    func index(_ note: Note) {
        guard embedder.isAvailable else { return }
        let noteID = note.id
        deleteChunks(for: noteID)

        let chunks = TextChunker.chunks(from: note.content)
        for (order, text) in chunks.enumerated() {
            guard let embedding = embedder.embed(text) else { continue }
            let chunk = NoteChunk(noteID: noteID, order: order, text: text, embedding: embedding, indexedAt: note.updatedAt)
            context.insert(chunk)
        }
        save()
    }

    /// Index only notes whose content changed since they were last indexed.
    func ensureIndexed(_ notes: [Note]) {
        guard embedder.isAvailable else { return }
        for note in notes where needsIndexing(note) {
            index(note)
        }
    }

    private func needsIndexing(_ note: Note) -> Bool {
        let noteID = note.id
        var descriptor = FetchDescriptor<NoteChunk>(predicate: #Predicate { $0.noteID == noteID })
        descriptor.fetchLimit = 1
        guard let existing = try? context.fetch(descriptor).first else {
            return !note.content.isEmpty
        }
        return existing.indexedAt < note.updatedAt
    }

    private func deleteChunks(for noteID: UUID) {
        let descriptor = FetchDescriptor<NoteChunk>(predicate: #Predicate { $0.noteID == noteID })
        if let existing = try? context.fetch(descriptor) {
            for chunk in existing { context.delete(chunk) }
        }
    }

    // MARK: Retrieval

    struct Match: Identifiable {
        let id: UUID
        let noteID: UUID
        let text: String
        let score: Float
    }

    /// Return the top-`limit` chunks most similar to `query`, optionally
    /// restricted to a set of notes.
    func search(query: String, in noteIDs: [UUID]? = nil, limit: Int = 8) -> [Match] {
        guard embedder.isAvailable, let queryVector = embedder.embed(query) else { return [] }

        let chunks: [NoteChunk]
        if let noteIDs {
            let idSet = noteIDs
            let descriptor = FetchDescriptor<NoteChunk>(predicate: #Predicate { idSet.contains($0.noteID) })
            chunks = (try? context.fetch(descriptor)) ?? []
        } else {
            chunks = (try? context.fetch(FetchDescriptor<NoteChunk>())) ?? []
        }

        return chunks
            .map { chunk in
                Match(
                    id: chunk.id,
                    noteID: chunk.noteID,
                    text: chunk.text,
                    score: EmbeddingMath.cosineSimilarity(queryVector, chunk.embedding)
                )
            }
            .sorted { $0.score > $1.score }
            .prefix(limit)
            .map { $0 }
    }

    private func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            AppLog.search.error("Semantic index save failed: \(error, privacy: .public)")
        }
    }
}
