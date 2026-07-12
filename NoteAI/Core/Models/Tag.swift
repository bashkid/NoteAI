//
//  Tag.swift
//  NoteAI
//
//  A lightweight, many-to-many label applied to notes.
//

import Foundation
import SwiftData

@Model
final class Tag {
    @Attribute(.unique) var id: UUID

    /// Normalized, case-insensitive unique name (without a leading '#').
    @Attribute(.unique) var name: String

    var colorRaw: String?
    var createdAt: Date

    /// Inverse of `Note.tags`. Declared without an explicit inverse here because
    /// the relationship's owning side is defined on `Note`.
    var notes: [Note]

    init(
        id: UUID = UUID(),
        name: String,
        color: PaletteColor? = nil,
        createdAt: Date = .now,
        notes: [Note] = []
    ) {
        self.id = id
        self.name = Tag.normalize(name)
        self.colorRaw = color?.rawValue
        self.createdAt = createdAt
        self.notes = notes
    }
}

extension Tag {
    var color: PaletteColor? {
        get { colorRaw.flatMap(PaletteColor.init(rawValue:)) }
        set { colorRaw = newValue?.rawValue }
    }

    var displayName: String { "#\(name)" }

    /// Lowercased, trimmed, '#'-stripped, whitespace-collapsed tag name.
    static func normalize(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if value.hasPrefix("#") { value.removeFirst() }
        value = value.replacingOccurrences(of: " ", with: "-")
        return value
    }
}
