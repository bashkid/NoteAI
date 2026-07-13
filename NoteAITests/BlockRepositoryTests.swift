//
//  BlockRepositoryTests.swift
//  NoteAITests
//
//  Covers block seeding, insertion, deletion, reordering and content sync.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

@MainActor
struct BlockRepositoryTests {

    private func makeEnvironment() -> AppEnvironment {
        AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
    }

    @Test func seedsBlocksFromLegacyContent() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "First line\nSecond line"

        let blocks = env.blockRepository.blocks(for: note)
        #expect(blocks.count == 2)
        #expect(blocks[0].text == "First line")
        #expect(blocks[1].text == "Second line")
        #expect(blocks.allSatisfy { $0.type == .paragraph })
    }

    @Test func emptyNoteSeedsSingleParagraph() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)

        let blocks = env.blockRepository.blocks(for: note)
        #expect(blocks.count == 1)
        #expect(blocks[0].type == .paragraph)
        #expect(blocks[0].text.isEmpty)
    }

    @Test func insertPlacesBlockAfterAnchorAndOrders() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "A\nB"
        let blocks = env.blockRepository.blocks(for: note)

        let inserted = env.blockRepository.insertBlock(.todo, after: blocks[0], in: note, text: "task")
        let updated = env.blockRepository.blocks(for: note)

        #expect(updated.count == 3)
        #expect(updated[1].id == inserted.id)
        #expect(updated.map(\.order) == [0, 1, 2])
    }

    @Test func deleteNeverLeavesNoteEmpty() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        let blocks = env.blockRepository.blocks(for: note)

        env.blockRepository.delete(blocks[0], in: note)
        let after = env.blockRepository.blocks(for: note)
        #expect(after.count == 1)
    }

    @Test func moveReordersBlocks() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "A\nB\nC"
        _ = env.blockRepository.blocks(for: note)

        env.blockRepository.move(in: note, fromOffsets: IndexSet(integer: 0), toOffset: 3)
        let after = env.blockRepository.blocks(for: note)
        #expect(after.map(\.text) == ["B", "C", "A"])
    }

    @Test func syncContentJoinsBlockText() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "A\nB"
        let blocks = env.blockRepository.blocks(for: note)
        blocks[1].text = "Bravo"

        env.blockRepository.syncContent(of: note)
        #expect(note.content == "A\nBravo")
    }

    @Test func dividerExcludedFromContent() {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.content = "A"
        let blocks = env.blockRepository.blocks(for: note)
        let divider = env.blockRepository.insertBlock(.divider, after: blocks[0], in: note, text: "")
        _ = env.blockRepository.insertBlock(.paragraph, after: divider, in: note, text: "B")

        env.blockRepository.syncContent(of: note)
        #expect(note.content == "A\nB")
    }
}
