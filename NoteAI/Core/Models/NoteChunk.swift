//
//  NoteChunk.swift
//  NoteAI
//
//  A chunk of a note's text with its on-device embedding, used for semantic
//  (vector) retrieval. Decoupled from `Note` via `noteID` so re-indexing is a
//  simple delete-and-insert.
//

import Foundation
import SwiftData

@Model
final class NoteChunk {
    @Attribute(.unique) var id: UUID
    var noteID: UUID
    var order: Int
    var text: String
    /// Raw little-endian `[Float]` embedding bytes.
    @Attribute(.externalStorage) var embeddingData: Data
    /// The note's `updatedAt` when this chunk was produced (staleness check).
    var indexedAt: Date

    init(
        id: UUID = UUID(),
        noteID: UUID,
        order: Int,
        text: String,
        embedding: [Float],
        indexedAt: Date
    ) {
        self.id = id
        self.noteID = noteID
        self.order = order
        self.text = text
        self.embeddingData = EmbeddingMath.data(from: embedding)
        self.indexedAt = indexedAt
    }
}

extension NoteChunk {
    var embedding: [Float] { EmbeddingMath.floats(from: embeddingData) }
}
