//
//  ChatRepositoryTests.swift
//  NoteAITests
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

@MainActor
struct ChatRepositoryTests {

    private func makeEnvironment() -> AppEnvironment {
        AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
    }

    @Test func createAndFetchSessions() throws {
        let env = makeEnvironment()
        let session = env.chatRepository.createSession()
        session.title = "Planning"
        env.chatRepository.save()

        let sessions = try env.chatRepository.sessions()
        #expect(sessions.contains { $0.id == session.id })
    }

    @Test func addMessagesOrdersByCreation() {
        let env = makeEnvironment()
        let session = env.chatRepository.createSession()
        env.chatRepository.addMessage(role: .user, content: "Hello", to: session)
        env.chatRepository.addMessage(role: .assistant, content: "Hi there", to: session)

        let ordered = session.orderedMessages
        #expect(ordered.count == 2)
        #expect(ordered.first?.role == .user)
        #expect(ordered.last?.content == "Hi there")
    }

    @Test func contextNoteIDsRoundTrip() {
        let env = makeEnvironment()
        let session = env.chatRepository.createSession()
        let ids = [UUID(), UUID()]
        session.contextNoteIDs = ids
        #expect(session.contextNoteIDs == ids)
    }

    @Test func deleteRemovesSession() throws {
        let env = makeEnvironment()
        let session = env.chatRepository.createSession()
        env.chatRepository.delete(session)
        #expect(try env.chatRepository.sessions().isEmpty)
    }
}
