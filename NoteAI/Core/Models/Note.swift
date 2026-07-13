//
//  Note.swift
//  NoteAI
//
//  The core note entity. Local-first: all content lives on device.
//

import Foundation
import SwiftData

@Model
final class Note {
    /// Stable identity used for linking, export and search indexing.
    @Attribute(.unique) var id: UUID

    var title: String

    /// Plain-text projection of the content. Always kept in sync with the rich
    /// representation so search, export and AI context have something canonical.
    var content: String

    /// JSON-encoded `AttributedString` capturing inline formatting (bold,
    /// italic, underline, strikethrough, color). Nil when the note is unformatted.
    @Attribute(.externalStorage) var richContentData: Data?

    var createdAt: Date
    var updatedAt: Date

    // MARK: Orthogonal flags

    var isFavorite: Bool
    var isPinned: Bool
    var isLocked: Bool

    /// Raw value of `NoteStatus`. Stored as `String` for migration stability.
    var statusRaw: String

    /// Raw value of an optional `PaletteColor`.
    var colorRaw: String?

    /// SF Symbol name used as the note's glyph in lists.
    var iconName: String?

    // MARK: Relationships

    var folder: Folder?

    @Relationship(deleteRule: .nullify, inverse: \Tag.notes)
    var tags: [Tag]

    @Relationship(deleteRule: .cascade, inverse: \Attachment.note)
    var attachments: [Attachment]

    @Relationship(deleteRule: .cascade, inverse: \NoteBlock.note)
    var blocks: [NoteBlock]

    /// Parent note, for nested sub-pages.
    var parent: Note?

    @Relationship(deleteRule: .nullify, inverse: \Note.parent)
    var children: [Note]

    init(
        id: UUID = UUID(),
        title: String = "",
        content: String = "",
        richContentData: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        isFavorite: Bool = false,
        isPinned: Bool = false,
        isLocked: Bool = false,
        status: NoteStatus = .active,
        color: PaletteColor? = nil,
        iconName: String? = nil,
        folder: Folder? = nil,
        tags: [Tag] = [],
        attachments: [Attachment] = [],
        blocks: [NoteBlock] = [],
        parent: Note? = nil,
        children: [Note] = []
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.richContentData = richContentData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isFavorite = isFavorite
        self.isPinned = isPinned
        self.isLocked = isLocked
        self.statusRaw = status.rawValue
        self.colorRaw = color?.rawValue
        self.iconName = iconName
        self.folder = folder
        self.tags = tags
        self.attachments = attachments
        self.blocks = blocks
        self.parent = parent
        self.children = children
    }
}

// MARK: - Convenience accessors

extension Note {
    var status: NoteStatus {
        get { NoteStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    var color: PaletteColor? {
        get { colorRaw.flatMap(PaletteColor.init(rawValue:)) }
        set { colorRaw = newValue?.rawValue }
    }

    /// A non-empty display title, falling back to the first line of content
    /// and finally to a localized placeholder.
    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let firstLine = content
            .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespaces)
        if let firstLine, !firstLine.isEmpty { return firstLine }
        return "New Note"
    }

    /// A short single-line preview of the body used in list rows.
    var contentPreview: String {
        let body: String
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty {
            // Title is derived from the first line, so skip it in the preview.
            body = content
                .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
                .dropFirst()
                .joined(separator: "\n")
        } else {
            body = content
        }
        let collapsed = body
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return collapsed.isEmpty ? "No additional text" : collapsed
    }

    var wordCount: Int {
        content.split { $0 == " " || $0.isNewline }.count
    }
}
