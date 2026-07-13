//
//  ChatRepository.swift
//  NoteAI
//

import Foundation
import SwiftData
import os

@MainActor
protocol ChatRepositoryProtocol: AnyObject {
    func sessions() throws -> [ChatSession]
    @discardableResult
    func createSession() -> ChatSession
    func delete(_ session: ChatSession)
    @discardableResult
    func addMessage(role: AIRole, content: String, to session: ChatSession) -> ChatMessage
    func touch(_ session: ChatSession)
    func save()
}

@MainActor
final class ChatRepository: ChatRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func sessions() throws -> [ChatSession] {
        try context.fetch(
            FetchDescriptor<ChatSession>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        )
    }

    @discardableResult
    func createSession() -> ChatSession {
        let session = ChatSession()
        context.insert(session)
        save()
        return session
    }

    func delete(_ session: ChatSession) {
        context.delete(session)
        save()
    }

    @discardableResult
    func addMessage(role: AIRole, content: String, to session: ChatSession) -> ChatMessage {
        let message = ChatMessage(role: role, content: content, session: session)
        context.insert(message)
        session.updatedAt = .now
        save()
        return message
    }

    func touch(_ session: ChatSession) {
        session.updatedAt = .now
        save()
    }

    func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            AppLog.repository.error("Chat save failed: \(error, privacy: .public)")
        }
    }
}
