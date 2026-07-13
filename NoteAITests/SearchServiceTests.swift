//
//  SearchServiceTests.swift
//  NoteAITests
//
//  Covers keyword search across title, content and tags.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

@MainActor
struct SearchServiceTests {

    private func makeService() -> (SearchService, AppEnvironment) {
        let env = AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
        let service = SearchService(noteRepository: env.noteRepository, semanticIndex: env.semanticIndex)
        return (service, env)
    }

    @Test func matchesTitle() {
        let (service, env) = makeService()
        let note = env.noteRepository.createNote(in: nil)
        note.title = "Quarterly Roadmap"
        note.content = "details"
        try? env.noteRepository.save()

        let results = service.search("roadmap", mode: .keyword)
        #expect(results.contains { $0.note.id == note.id && $0.matchKind == "Title" })
    }

    @Test func matchesContent() {
        let (service, env) = makeService()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "Buy milk and eggs"
        try? env.noteRepository.save()

        let results = service.search("eggs", mode: .keyword)
        #expect(results.first?.note.id == note.id)
        #expect(results.first?.matchKind == "Content")
    }

    @Test func matchesTag() {
        let (service, env) = makeService()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "no keyword here"
        let tag = env.tagRepository.findOrCreate(name: "urgent")
        note.tags.append(tag)
        try? env.noteRepository.save()

        let results = service.search("urgent", mode: .keyword)
        #expect(results.contains { $0.note.id == note.id && $0.matchKind == "Tag" })
    }

    @Test func emptyQueryReturnsNothing() {
        let (service, _) = makeService()
        #expect(service.search("   ", mode: .keyword).isEmpty)
    }
}
