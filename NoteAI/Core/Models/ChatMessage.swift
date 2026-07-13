//
//  ChatMessage.swift
//  NoteAI
//
//  A single message in a chat session. Roles reuse the AI layer's `AIRole`.
//

import Foundation
import SwiftData

@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var roleRaw: String
    var content: String
    var createdAt: Date

    var session: ChatSession?

    init(
        id: UUID = UUID(),
        role: AIRole,
        content: String,
        createdAt: Date = .now,
        session: ChatSession? = nil
    ) {
        self.id = id
        self.roleRaw = role.rawValue
        self.content = content
        self.createdAt = createdAt
        self.session = session
    }
}

extension ChatMessage {
    var role: AIRole {
        get { AIRole(rawValue: roleRaw) ?? .assistant }
        set { roleRaw = newValue.rawValue }
    }
}
