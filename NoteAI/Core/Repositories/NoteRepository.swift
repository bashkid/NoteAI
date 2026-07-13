//
//  NoteRepository.swift
//  NoteAI
//
//  Repository abstraction over note persistence. The protocol lets view models
//  depend on behavior, not on SwiftData, keeping the domain testable and the
//  storage engine swappable.
//

import Foundation
import SwiftData
import os

@MainActor
protocol NoteRepositoryProtocol: AnyObject {
    /// Create and insert a new empty note, optionally within a folder.
    @discardableResult
    func createNote(in folder: Folder?) -> Note

    /// Fetch notes for a scope, filtered by free-text search and ordered by `sort`.
    func notes(in scope: NoteScope, searchText: String, sort: NoteSortOrder) throws -> [Note]

    /// Look up a single note by its stable identifier.
    func note(with id: UUID) throws -> Note?

    /// Create a nested sub-page under a parent note.
    @discardableResult
    func createSubpage(of parent: Note) -> Note

    /// Create a note with a given title (used when following an unresolved link).
    @discardableResult
    func createNote(titled title: String) -> Note

    /// Insert an attachment and associate it with a note.
    func addAttachment(_ attachment: Attachment, to note: Note)

    /// Persist any pending changes in the context.
    func save() throws

    // MARK: State transitions

    func setFavorite(_ note: Note, _ isFavorite: Bool)
    func setPinned(_ note: Note, _ isPinned: Bool)
    func moveToTrash(_ note: Note)
    func restore(_ note: Note)
    func archive(_ note: Note)
    func unarchive(_ note: Note)

    /// Permanently remove a note from the store.
    func deletePermanently(_ note: Note)

    /// Duplicate a note including its metadata (attachments are not copied in v1).
    @discardableResult
    func duplicate(_ note: Note) -> Note

    /// Empty the trash, permanently deleting all trashed notes.
    func emptyTrash() throws
}

@MainActor
final class NoteRepository: NoteRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: Create

    @discardableResult
    func createNote(in folder: Folder?) -> Note {
        let note = Note(folder: folder)
        context.insert(note)
        trySave()
        return note
    }

    // MARK: Query

    func notes(in scope: NoteScope, searchText: String, sort: NoteSortOrder) throws -> [Note] {
        var descriptor = FetchDescriptor<Note>(predicate: predicate(for: scope))
        descriptor.sortBy = sortDescriptors(for: sort)
        if case .recent = scope {
            descriptor.fetchLimit = 50
        }

        var results = try context.fetch(descriptor)

        // Tag membership and free-text search are applied in-memory. The dedicated
        // full-text search index (a later phase) replaces the text scan for scale.
        if case let .tag(tagID) = scope {
            results = results.filter { note in note.tags.contains { $0.id == tagID } }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            results = results.filter { note in
                note.title.localizedCaseInsensitiveContains(query)
                    || note.content.localizedCaseInsensitiveContains(query)
            }
        }
        return results
    }

    func note(with id: UUID) throws -> Note? {
        var descriptor = FetchDescriptor<Note>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    @discardableResult
    func createSubpage(of parent: Note) -> Note {
        let note = Note(folder: parent.folder, parent: parent)
        context.insert(note)
        parent.updatedAt = .now
        trySave()
        return note
    }

    @discardableResult
    func createNote(titled title: String) -> Note {
        let note = Note(title: title)
        context.insert(note)
        trySave()
        return note
    }

    func addAttachment(_ attachment: Attachment, to note: Note) {
        attachment.note = note
        context.insert(attachment)
        note.updatedAt = .now
        trySave()
    }

    // MARK: Persistence

    func save() throws {
        guard context.hasChanges else { return }
        try context.save()
    }

    // MARK: State transitions

    func setFavorite(_ note: Note, _ isFavorite: Bool) {
        note.isFavorite = isFavorite
        touch(note)
    }

    func setPinned(_ note: Note, _ isPinned: Bool) {
        note.isPinned = isPinned
        touch(note)
    }

    func moveToTrash(_ note: Note) {
        note.status = .trashed
        note.isPinned = false
        touch(note)
    }

    func restore(_ note: Note) {
        note.status = .active
        touch(note)
    }

    func archive(_ note: Note) {
        note.status = .archived
        note.isPinned = false
        touch(note)
    }

    func unarchive(_ note: Note) {
        note.status = .active
        touch(note)
    }

    func deletePermanently(_ note: Note) {
        context.delete(note)
        trySave()
    }

    @discardableResult
    func duplicate(_ note: Note) -> Note {
        let copy = Note(
            title: note.title.isEmpty ? "" : "\(note.title) Copy",
            content: note.content,
            richContentData: note.richContentData,
            isFavorite: false,
            isPinned: false,
            status: .active,
            color: note.color,
            iconName: note.iconName,
            folder: note.folder,
            tags: note.tags
        )
        context.insert(copy)
        trySave()
        return copy
    }

    func emptyTrash() throws {
        let trashed = try context.fetch(
            FetchDescriptor<Note>(predicate: #Predicate { $0.statusRaw == "trashed" })
        )
        for note in trashed { context.delete(note) }
        try save()
    }

    // MARK: Helpers

    private func touch(_ note: Note) {
        note.updatedAt = .now
        trySave()
    }

    private func trySave() {
        do {
            try save()
        } catch {
            AppLog.repository.error("Note save failed: \(error, privacy: .public)")
        }
    }

    private func predicate(for scope: NoteScope) -> Predicate<Note> {
        // NoteStatus raw values, inlined because #Predicate cannot call the enum.
        let active = NoteStatus.active.rawValue
        let archived = NoteStatus.archived.rawValue
        let trashed = NoteStatus.trashed.rawValue

        switch scope {
        case .all, .recent, .tag:
            return #Predicate { $0.statusRaw == active }
        case .favorites:
            return #Predicate { $0.statusRaw == active && $0.isFavorite }
        case let .folder(folderID):
            return #Predicate { $0.statusRaw == active && $0.folder?.id == folderID }
        case .archived:
            return #Predicate { $0.statusRaw == archived }
        case .trash:
            return #Predicate { $0.statusRaw == trashed }
        }
    }

    private func sortDescriptors(for sort: NoteSortOrder) -> [SortDescriptor<Note>] {
        switch sort {
        case .updatedDescending: return [SortDescriptor(\.updatedAt, order: .reverse)]
        case .updatedAscending: return [SortDescriptor(\.updatedAt, order: .forward)]
        case .createdDescending: return [SortDescriptor(\.createdAt, order: .reverse)]
        case .createdAscending: return [SortDescriptor(\.createdAt, order: .forward)]
        case .titleAscending: return [SortDescriptor(\.title, order: .forward)]
        case .titleDescending: return [SortDescriptor(\.title, order: .reverse)]
        }
    }
}
