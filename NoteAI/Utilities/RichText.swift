//
//  RichText.swift
//  NoteAI
//
//  Serialization for the editor's `AttributedString` content. Rich text is
//  persisted as JSON (including the SwiftUI attribute scope so fonts, underline,
//  strikethrough and colors survive), while a plain-text projection is kept on
//  the note for search, previews, AI context and export.
//

import Foundation
import SwiftUI

enum RichTextCodec {
    /// Encode rich text to `Data` for storage. Returns nil if the string is
    /// effectively plain (so we don't waste storage on unformatted notes).
    static func encode(_ attributed: AttributedString) -> Data? {
        guard attributed.runs.contains(where: { $0.attributes != AttributeContainer() }) else {
            return nil
        }
        return try? JSONEncoder().encode(attributed, configuration: AttributeScopes.SwiftUIAttributes.self)
    }

    /// Decode rich text previously produced by `encode`.
    static func decode(_ data: Data) -> AttributedString? {
        try? JSONDecoder().decode(AttributedString.self, from: data, configuration: AttributeScopes.SwiftUIAttributes.self)
    }

    /// The plain-text projection of an attributed string.
    static func plainText(_ attributed: AttributedString) -> String {
        String(attributed.characters)
    }
}
