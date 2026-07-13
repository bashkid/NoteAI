//
//  BacklinkServiceTests.swift
//  NoteAITests
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

struct WikiLinkParsingTests {

    @Test func extractsLinkTitles() {
        let titles = BacklinkService.linkTitles(in: "See [[Alpha]] and [[Beta Note]] here.")
        #expect(titles == ["Alpha", "Beta Note"])
    }

    @Test func ignoresPlainText() {
        #expect(BacklinkService.linkTitles(in: "no links here").isEmpty)
    }

    @Test func deduplicatesRepeatedLinks() {
        #expect(BacklinkService.linkTitles(in: "[[X]] then [[X]] again") == ["X"])
    }
}

@MainActor
struct BacklinkServiceTests {

    private func makeEnvironment() -> AppEnvironment {
        AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
    }

    @Test func resolvesAndComputesBacklinks() throws {
        let env = makeEnvironment()
        let alpha = env.noteRepository.createNote(in: nil)
        alpha.title = "Alpha"
        let beta = env.noteRepository.createNote(in: nil)
        beta.title = "Beta"
        beta.content = "This references [[Alpha]] in its body."
        try env.noteRepository.save()

        let service = BacklinkService(noteRepository: env.noteRepository)
        #expect(service.resolve(title: "alpha")?.id == alpha.id)

        let outgoing = service.outgoingLinks(for: beta)
        #expect(outgoing.first?.target?.id == alpha.id)

        let backlinks = service.backlinks(to: alpha)
        #expect(backlinks.contains { $0.id == beta.id })
    }

    @Test func unresolvedLinkHasNoTarget() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "[[Nonexistent Page]]"

        let service = BacklinkService(noteRepository: env.noteRepository)
        let outgoing = service.outgoingLinks(for: note)
        #expect(outgoing.first?.title == "Nonexistent Page")
        #expect(outgoing.first?.target == nil)
    }

    @Test func createSubpageLinksToParent() {
        let env = makeEnvironment()
        let parent = env.noteRepository.createNote(in: nil)
        let child = env.noteRepository.createSubpage(of: parent)

        #expect(child.parent?.id == parent.id)
        #expect(parent.children.contains { $0.id == child.id })
    }
}
