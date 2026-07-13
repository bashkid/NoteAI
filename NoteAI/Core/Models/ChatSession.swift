//
//  ChatSession.swift
//  NoteAI
//
//  A saved AI chat conversation with its user-selected note context.
//

import Foundation
import SwiftData

@Model
final class ChatSession {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date

    /// JSON-encoded [UUID] of notes explicitly chosen as context.
    var contextNoteIDsData: Data?
    /// When true, the whole library is used as context instead of specific notes.
    var useEntireLibrary: Bool

    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.session)
    var messages: [ChatMessage]

    init(
        id: UUID = UUID(),
        title: String = "New Chat",
        createdAt: Date = .now,
        updatedAt: Date = .now,
        contextNoteIDsData: Data? = nil,
        useEntireLibrary: Bool = false,
        messages: [ChatMessage] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.contextNoteIDsData = contextNoteIDsData
        self.useEntireLibrary = useEntireLibrary
        self.messages = messages
    }
}

extension ChatSession {
    var contextNoteIDs: [UUID] {
        get {
            guard let contextNoteIDsData else { return [] }
            return (try? JSONDecoder().decode([UUID].self, from: contextNoteIDsData)) ?? []
        }
        set {
            contextNoteIDsData = try? JSONEncoder().encode(newValue)
        }
    }

    var orderedMessages: [ChatMessage] {
        messages.sorted { $0.createdAt < $1.createdAt }
    }
}
