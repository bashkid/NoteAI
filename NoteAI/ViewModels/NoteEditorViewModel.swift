//
//  NoteEditorViewModel.swift
//  NoteAI
//
//  Manages a single note being edited, including debounced autosave. The note
//  itself is a SwiftData `@Model`, so field edits mutate the persistent object
//  directly; this type controls *when* those changes are flushed and keeps
//  `updatedAt` accurate.
//

import Foundation
import Observation
import SwiftUI
import os

@MainActor
@Observable
final class NoteEditorViewModel {
    let note: Note

    /// True briefly after a save completes, for a subtle "Saved" affordance.
    private(set) var didSaveRecently = false

    private let repository: any NoteRepositoryProtocol
    private let tagRepository: any TagRepositoryProtocol
    private var autosaveTask: Task<Void, Never>?

    /// Debounce window before flushing edits to disk.
    private let autosaveDelay: Duration = .milliseconds(600)

    init(
        note: Note,
        repository: any NoteRepositoryProtocol,
        tagRepository: any TagRepositoryProtocol
    ) {
        self.note = note
        self.repository = repository
        self.tagRepository = tagRepository
    }

    /// The attributed content to seed the editor with: the stored rich text if
    /// present, otherwise the plain text.
    func loadedAttributedContent() -> AttributedString {
        if let data = note.richContentData, let attributed = RichTextCodec.decode(data) {
            return attributed
        }
        return AttributedString(note.content)
    }

    /// Persist edited rich text: refresh the plain-text projection, store the
    /// encoded rich representation, then schedule an autosave.
    func updateContent(_ attributed: AttributedString) {
        note.content = RichTextCodec.plainText(attributed)
        note.richContentData = RichTextCodec.encode(attributed)
        contentDidChange()
    }

    /// Call whenever editable content changes. Coalesces rapid edits into a
    /// single save after the debounce window.
    func contentDidChange() {
        autosaveTask?.cancel()
        autosaveTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: self.autosaveDelay)
            if Task.isCancelled { return }
            self.saveNow()
        }
    }

    /// Flush immediately (e.g. when leaving the editor).
    func saveNow() {
        autosaveTask?.cancel()
        note.updatedAt = .now
        do {
            try repository.save()
            flashSaved()
        } catch {
            AppLog.ui.error("Editor save failed: \(error, privacy: .public)")
        }
    }

    private func flashSaved() {
        didSaveRecently = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            self?.didSaveRecently = false
        }
    }

    // MARK: Metadata actions

    func toggleFavorite() {
        repository.setFavorite(note, !note.isFavorite)
    }

    func togglePin() {
        repository.setPinned(note, !note.isPinned)
    }

    func setColor(_ color: PaletteColor?) {
        note.color = color
        contentDidChange()
    }

    func addTag(named raw: String) {
        let name = Tag.normalize(raw)
        guard !name.isEmpty else { return }
        guard !note.tags.contains(where: { $0.name == name }) else { return }
        let tag = tagRepository.findOrCreate(name: name)
        note.tags.append(tag)
        contentDidChange()
    }

    func removeTag(_ tag: Tag) {
        note.tags.removeAll { $0.id == tag.id }
        contentDidChange()
    }

    func moveTo(folder: Folder?) {
        note.folder = folder
        contentDidChange()
    }
}
