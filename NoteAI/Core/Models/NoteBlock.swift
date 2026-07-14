//
//  NoteBlock.swift
//  NoteAI
//
//  A single block within a note document. Notes are an ordered list of blocks;
//  the note's plain `content` is kept as a projection of the block text for
//  search, AI context and export.
//

import Foundation
import SwiftData

@Model
final class NoteBlock {
    @Attribute(.unique) var id: UUID

    var typeRaw: String
    var text: String

    /// Ordering within the note (ascending).
    var order: Int

    // Type-specific state
    var isChecked: Bool      // .todo
    var isCollapsed: Bool    // .toggle / .toggleHeading
    var language: String?    // .code / .mermaid / .equation
    var colorRaw: String?    // .callout / text color

    /// Links a media block to its `Attachment` (image / video / audio / file).
    var attachmentID: UUID?
    /// URL for web bookmarks / video embeds, or the target note id for links.
    var urlString: String?

    var note: Note?

    init(
        id: UUID = UUID(),
        type: BlockType = .paragraph,
        text: String = "",
        order: Int = 0,
        isChecked: Bool = false,
        isCollapsed: Bool = false,
        language: String? = nil,
        color: PaletteColor? = nil,
        attachmentID: UUID? = nil,
        urlString: String? = nil,
        note: Note? = nil
    ) {
        self.id = id
        self.typeRaw = type.rawValue
        self.text = text
        self.order = order
        self.isChecked = isChecked
        self.isCollapsed = isCollapsed
        self.language = language
        self.colorRaw = color?.rawValue
        self.attachmentID = attachmentID
        self.urlString = urlString
        self.note = note
    }
}

extension NoteBlock {
    var type: BlockType {
        get { BlockType(rawValue: typeRaw) ?? .paragraph }
        set { typeRaw = newValue.rawValue }
    }

    var color: PaletteColor? {
        get { colorRaw.flatMap(PaletteColor.init(rawValue:)) }
        set { colorRaw = newValue?.rawValue }
    }
}
