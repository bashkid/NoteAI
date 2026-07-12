//
//  Attachment.swift
//  NoteAI
//
//  Binary content attached to a note. Large payloads are stored externally by
//  SwiftData to keep the database file small and queries fast.
//

import Foundation
import SwiftData

@Model
final class Attachment {
    @Attribute(.unique) var id: UUID

    var filename: String
    var kindRaw: String
    var createdAt: Date

    /// The raw bytes. `.externalStorage` keeps large blobs out of the SQLite store.
    @Attribute(.externalStorage) var data: Data?

    /// Extracted / OCR / transcription text, populated by later phases. Kept here
    /// so search and AI context can include attachment content.
    var extractedText: String?

    var note: Note?

    init(
        id: UUID = UUID(),
        filename: String,
        kind: AttachmentKind,
        createdAt: Date = .now,
        data: Data? = nil,
        extractedText: String? = nil,
        note: Note? = nil
    ) {
        self.id = id
        self.filename = filename
        self.kindRaw = kind.rawValue
        self.createdAt = createdAt
        self.data = data
        self.extractedText = extractedText
        self.note = note
    }
}

extension Attachment {
    var kind: AttachmentKind {
        get { AttachmentKind(rawValue: kindRaw) ?? .file }
        set { kindRaw = newValue.rawValue }
    }
}
