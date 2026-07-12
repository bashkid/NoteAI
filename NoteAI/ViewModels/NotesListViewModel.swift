//
//  NotesListViewModel.swift
//  NoteAI
//
//  Drives the notes list for a given scope. Owns query state (search / sort),
//  delegates all persistence to the repository, and exposes pinned vs. regular
//  notes for sectioned display.
//

import Foundation
import Observation
import os

@MainActor
@Observable
final class NotesListViewModel {
    var scope: NoteScope
    var sort: NoteSortOrder = .updatedDescending {
        didSet { load() }
    }
    var searchText: String = "" {
        didSet { load() }
    }

    private(set) var pinnedNotes: [Note] = []
    private(set) var otherNotes: [Note] = []
    private(set) var loadError: String?

    private var repository: (any NoteRepositoryProtocol)?

    init(scope: NoteScope) {
        self.scope = scope
    }

    /// Injects the repository. Called once from the view once the environment is
    /// available. Idempotent so it is safe to call from `.task`.
    func configure(repository: any NoteRepositoryProtocol) {
        guard self.repository == nil else { return }
        self.repository = repository
        load()
    }

    var isEmpty: Bool { pinnedNotes.isEmpty && otherNotes.isEmpty }

    var totalCount: Int { pinnedNotes.count + otherNotes.count }

    func load() {
        guard let repository else { return }
        do {
            let notes = try repository.notes(in: scope, searchText: searchText, sort: sort)
            if pinningApplies {
                pinnedNotes = notes.filter(\.isPinned)
                otherNotes = notes.filter { !$0.isPinned }
            } else {
                pinnedNotes = []
                otherNotes = notes
            }
            loadError = nil
        } catch {
            loadError = error.localizedDescription
            AppLog.ui.error("Notes load failed: \(error, privacy: .public)")
        }
    }

    /// Pinning only floats notes to the top in "live" browsing scopes.
    private var pinningApplies: Bool {
        switch scope {
        case .all, .favorites, .recent, .folder, .tag: return true
        case .archived, .trash: return false
        }
    }

    // MARK: Mutations

    @discardableResult
    func createNote(in folder: Folder?) -> Note? {
        guard let repository else { return nil }
        let note = repository.createNote(in: folder)
        load()
        return note
    }

    func toggleFavorite(_ note: Note) {
        repository?.setFavorite(note, !note.isFavorite)
        load()
    }

    func togglePin(_ note: Note) {
        repository?.setPinned(note, !note.isPinned)
        load()
    }

    func moveToTrash(_ note: Note) {
        repository?.moveToTrash(note)
        load()
    }

    func restore(_ note: Note) {
        repository?.restore(note)
        load()
    }

    func archive(_ note: Note) {
        repository?.archive(note)
        load()
    }

    func unarchive(_ note: Note) {
        repository?.unarchive(note)
        load()
    }

    func duplicate(_ note: Note) {
        repository?.duplicate(note)
        load()
    }

    func deletePermanently(_ note: Note) {
        repository?.deletePermanently(note)
        load()
    }

    func emptyTrash() {
        try? repository?.emptyTrash()
        load()
    }
}
