//
//  BacklinkService.swift
//  NoteAI
//
//  Wiki-style linking. Parses `[[Note Title]]` references, resolves them to
//  notes, and computes backlinks (notes that reference a given note).
//

import Foundation

@MainActor
final class BacklinkService {
    private let noteRepository: any NoteRepositoryProtocol

    init(noteRepository: any NoteRepositoryProtocol) {
        self.noteRepository = noteRepository
    }

    /// Extract the titles referenced by `[[...]]` links in text.
    nonisolated static func linkTitles(in text: String) -> [String] {
        guard let regex = try? Regex("\\[\\[([^\\]]+)\\]\\]") else { return [] }
        var titles: [String] = []
        for match in text.matches(of: regex) {
            if match.count > 1, let sub = match[1].substring {
                let title = sub.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty, !titles.contains(title) { titles.append(title) }
            }
        }
        return titles
    }

    struct OutgoingLink: Identifiable {
        let id = UUID()
        let title: String
        let target: Note?
    }

    /// Outgoing links from a note, each resolved to a target note when one exists.
    func outgoingLinks(for note: Note) -> [OutgoingLink] {
        Self.linkTitles(in: note.content).map { OutgoingLink(title: $0, target: resolve(title: $0)) }
    }

    /// Find an active note whose title matches `title` (case-insensitive).
    func resolve(title: String) -> Note? {
        let notes = (try? noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)) ?? []
        return notes.first { $0.title.compare(title, options: .caseInsensitive) == .orderedSame }
    }

    /// Notes that reference `note` via a `[[title]]` link.
    func backlinks(to note: Note) -> [Note] {
        let title = note.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return [] }
        let needle = "[[\(title)]]"
        let notes = (try? noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)) ?? []
        return notes.filter { $0.id != note.id && $0.content.localizedCaseInsensitiveContains(needle) }
    }
}
