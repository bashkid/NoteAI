//
//  Folder.swift
//  NoteAI
//
//  A hierarchical container for notes. Folders can nest arbitrarily deep.
//

import Foundation
import SwiftData

@Model
final class Folder {
    @Attribute(.unique) var id: UUID

    var name: String
    var iconName: String
    var colorRaw: String?
    var createdAt: Date
    var updatedAt: Date

    /// Manual ordering index within the parent's children.
    var sortIndex: Int

    // MARK: Relationships

    var parent: Folder?

    @Relationship(deleteRule: .cascade, inverse: \Folder.parent)
    var children: [Folder]

    @Relationship(deleteRule: .nullify, inverse: \Note.folder)
    var notes: [Note]

    init(
        id: UUID = UUID(),
        name: String = "New Folder",
        iconName: String = "folder",
        color: PaletteColor? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        sortIndex: Int = 0,
        parent: Folder? = nil,
        children: [Folder] = [],
        notes: [Note] = []
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorRaw = color?.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.sortIndex = sortIndex
        self.parent = parent
        self.children = children
        self.notes = notes
    }
}

extension Folder {
    var color: PaletteColor? {
        get { colorRaw.flatMap(PaletteColor.init(rawValue:)) }
        set { colorRaw = newValue?.rawValue }
    }

    /// Count of notes directly in this folder that are still active (not trashed/archived).
    var activeNoteCount: Int {
        notes.filter { $0.status == .active }.count
    }
}
