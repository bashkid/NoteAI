//
//  BlockFeatureTests.swift
//  NoteAITests
//
//  Covers the expanded block palette: categories, media attachment, page links
//  and outline headings.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

struct BlockTypeCategoryTests {

    @Test func everyTypeBelongsToACategoryAndIsListed() {
        for category in BlockType.Category.allCases {
            let members = BlockType.allCases.filter { $0.category == category }
            #expect(!members.isEmpty)
        }
        // Union of all categories covers every case exactly once.
        let grouped = BlockType.Category.allCases.flatMap { cat in BlockType.allCases.filter { $0.category == cat } }
        #expect(Set(grouped) == Set(BlockType.allCases))
        #expect(grouped.count == BlockType.allCases.count)
    }

    @Test func mediaTypesReportIsMedia() {
        #expect(BlockType.image.isMedia)
        #expect(BlockType.file.isMedia)
        #expect(!BlockType.paragraph.isMedia)
        #expect(!BlockType.bookmark.isMedia) // bookmark is URL-backed, not attachment media
    }
}

@MainActor
struct BlockFeatureTests {

    private func makeVM() -> (BlockEditorViewModel, AppEnvironment, Note) {
        let env = AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
        let note = env.noteRepository.createNote(in: nil)
        let vm = BlockEditorViewModel(note: note, repository: env.blockRepository, noteRepository: env.noteRepository)
        return (vm, env, note)
    }

    @Test func attachMediaLinksAttachmentToBlock() {
        let (vm, _, note) = makeVM()
        let block = vm.blocks.first!
        vm.convert(block, to: .image)
        vm.attachMedia(data: Data([0xFF, 0xD8, 0xFF]), filename: "pic.jpg", kind: .image, to: block)

        #expect(block.attachmentID != nil)
        #expect(vm.attachment(for: block)?.filename == "pic.jpg")
        #expect(note.attachments.contains { $0.id == block.attachmentID })
    }

    @Test func createLinkedPageMakesSubpage() {
        let (vm, _, note) = makeVM()
        let block = vm.blocks.first!
        vm.convert(block, to: .page)
        let child = vm.createLinkedPage(for: block, title: "Child")

        #expect(child.parent?.id == note.id)
        #expect(block.urlString == child.id.uuidString)
        #expect(vm.linkedNote(for: block)?.id == child.id)
    }

    @Test func headingsReturnsOnlyHeadingBlocks() {
        let (vm, _, note) = makeVM()
        let first = vm.blocks.first!
        vm.convert(first, to: .heading1)
        first.text = "Intro"
        let h2 = vm.blocks.first!
        _ = h2
        vm.insertBlock(.paragraph, after: first)
        let para = vm.blocks.last!
        vm.insertBlock(.heading2, after: para)

        let headingTexts = vm.headings.map(\.type)
        #expect(headingTexts.contains(.heading1))
        #expect(headingTexts.contains(.heading2))
        #expect(!headingTexts.contains(.paragraph))
    }
}
