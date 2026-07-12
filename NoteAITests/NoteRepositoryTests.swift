//
//  NoteRepositoryTests.swift
//  NoteAITests
//
//  Exercises the note/folder/tag repositories against an in-memory store.
//

import Testing
import Foundation
import SwiftData
@testable import NoteAI

@MainActor
struct NoteRepositoryTests {

    /// Builds a fresh, empty in-memory environment for each test.
    private func makeEnvironment() -> AppEnvironment {
        AppEnvironment(modelContainer: PersistenceController.makeInMemoryContainer())
    }

    @Test func createNoteInsertsActiveNote() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)

        #expect(note.status == .active)
        let all = try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)
        #expect(all.count == 1)
        #expect(all.first?.id == note.id)
    }

    @Test func favoriteAndPinTransitions() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)

        env.noteRepository.setFavorite(note, true)
        env.noteRepository.setPinned(note, true)

        let favorites = try env.noteRepository.notes(in: .favorites, searchText: "", sort: .updatedDescending)
        #expect(favorites.contains { $0.id == note.id })
        #expect(note.isPinned)
    }

    @Test func trashRestoreAndArchiveMoveBetweenScopes() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)

        env.noteRepository.moveToTrash(note)
        #expect(try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending).isEmpty)
        #expect(try env.noteRepository.notes(in: .trash, searchText: "", sort: .updatedDescending).count == 1)

        env.noteRepository.restore(note)
        #expect(try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending).count == 1)

        env.noteRepository.archive(note)
        #expect(try env.noteRepository.notes(in: .archived, searchText: "", sort: .updatedDescending).count == 1)
        #expect(try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending).isEmpty)
    }

    @Test func searchMatchesTitleAndContent() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.title = "Quarterly Roadmap"
        note.content = "Ship the block editor and semantic search."
        try env.noteRepository.save()

        #expect(try env.noteRepository.notes(in: .all, searchText: "roadmap", sort: .updatedDescending).count == 1)
        #expect(try env.noteRepository.notes(in: .all, searchText: "semantic", sort: .updatedDescending).count == 1)
        #expect(try env.noteRepository.notes(in: .all, searchText: "nonexistent", sort: .updatedDescending).isEmpty)
    }

    @Test func duplicateCreatesIndependentCopy() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        note.title = "Original"
        note.content = "Body"
        try env.noteRepository.save()

        let copy = env.noteRepository.duplicate(note)
        #expect(copy.id != note.id)
        #expect(copy.content == "Body")
        #expect(try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending).count == 2)
    }

    @Test func emptyTrashRemovesOnlyTrashedNotes() throws {
        let env = makeEnvironment()
        let keep = env.noteRepository.createNote(in: nil)
        let discard = env.noteRepository.createNote(in: nil)
        env.noteRepository.moveToTrash(discard)

        try env.noteRepository.emptyTrash()

        let all = try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)
        #expect(all.count == 1)
        #expect(all.first?.id == keep.id)
    }

    @Test func folderScopeFiltersNotes() throws {
        let env = makeEnvironment()
        let folder = env.folderRepository.createFolder(name: "Work", parent: nil)
        let inFolder = env.noteRepository.createNote(in: folder)
        _ = env.noteRepository.createNote(in: nil)

        let scoped = try env.noteRepository.notes(in: .folder(folder.id), searchText: "", sort: .updatedDescending)
        #expect(scoped.count == 1)
        #expect(scoped.first?.id == inFolder.id)
    }

    @Test func deletingFolderDetachesNotes() throws {
        let env = makeEnvironment()
        let folder = env.folderRepository.createFolder(name: "Temp", parent: nil)
        let note = env.noteRepository.createNote(in: folder)

        env.folderRepository.delete(folder)

        #expect(note.folder == nil)
        let all = try env.noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)
        #expect(all.contains { $0.id == note.id })
    }

    @Test func tagFindOrCreateIsIdempotentAndNormalizes() throws {
        let env = makeEnvironment()
        let first = env.tagRepository.findOrCreate(name: "#Ideas ")
        let second = env.tagRepository.findOrCreate(name: "ideas")

        #expect(first.id == second.id)
        #expect(first.name == "ideas")
        #expect(try env.tagRepository.allTags().count == 1)
    }

    @Test func tagScopeReturnsTaggedNotes() throws {
        let env = makeEnvironment()
        let tag = env.tagRepository.findOrCreate(name: "urgent")
        let note = env.noteRepository.createNote(in: nil)
        note.tags.append(tag)
        try env.noteRepository.save()
        _ = env.noteRepository.createNote(in: nil)

        let scoped = try env.noteRepository.notes(in: .tag(tag.id), searchText: "", sort: .updatedDescending)
        #expect(scoped.count == 1)
        #expect(scoped.first?.id == note.id)
    }

    @Test func sortOrderOrdersByTitle() throws {
        let env = makeEnvironment()
        let a = env.noteRepository.createNote(in: nil); a.title = "Alpha"
        let b = env.noteRepository.createNote(in: nil); b.title = "Zeta"
        try env.noteRepository.save()

        let ascending = try env.noteRepository.notes(in: .all, searchText: "", sort: .titleAscending)
        #expect(ascending.first?.title == "Alpha")
        let descending = try env.noteRepository.notes(in: .all, searchText: "", sort: .titleDescending)
        #expect(descending.first?.title == "Zeta")
    }

    @Test func addAttachmentLinksAudioToNote() throws {
        let env = makeEnvironment()
        let note = env.noteRepository.createNote(in: nil)
        let attachment = Attachment(
            filename: "recording.m4a",
            kind: .audio,
            data: Data([0x1, 0x2, 0x3]),
            extractedText: "hello world"
        )

        env.noteRepository.addAttachment(attachment, to: note)

        #expect(note.attachments.count == 1)
        #expect(note.attachments.first?.kind == .audio)
        #expect(note.attachments.first?.extractedText == "hello world")
        #expect(attachment.note?.id == note.id)
    }
}
