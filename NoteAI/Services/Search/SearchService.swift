//
//  SearchService.swift
//  NoteAI
//
//  Unified search across notes: fast keyword matching over titles / content /
//  tags, plus on-device semantic (meaning-based) search via the vector index.
//

import Foundation

@MainActor
final class SearchService {
    enum Mode: String, CaseIterable, Identifiable, Sendable {
        case keyword
        case semantic
        var id: String { rawValue }
        var title: String { self == .keyword ? "Keyword" : "Semantic" }
    }

    struct Result: Identifiable {
        let id: UUID
        let note: Note
        let snippet: String
        let matchKind: String
    }

    private let noteRepository: any NoteRepositoryProtocol
    private let semanticIndex: SemanticIndexService

    init(noteRepository: any NoteRepositoryProtocol, semanticIndex: SemanticIndexService) {
        self.noteRepository = noteRepository
        self.semanticIndex = semanticIndex
    }

    var semanticAvailable: Bool { semanticIndex.isAvailable }

    func search(_ rawQuery: String, mode: Mode) -> [Result] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        switch mode {
        case .keyword: return keywordSearch(query)
        case .semantic: return semanticSearch(query)
        }
    }

    // MARK: Keyword

    private func keywordSearch(_ query: String) -> [Result] {
        let all = (try? noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)) ?? []
        var results: [Result] = []
        for note in all {
            if note.title.localizedCaseInsensitiveContains(query) {
                results.append(Result(id: note.id, note: note, snippet: snippet(note, query), matchKind: "Title"))
            } else if note.content.localizedCaseInsensitiveContains(query) {
                results.append(Result(id: note.id, note: note, snippet: snippet(note, query), matchKind: "Content"))
            } else if note.tags.contains(where: { $0.name.localizedCaseInsensitiveContains(query) }) {
                results.append(Result(id: note.id, note: note, snippet: note.contentPreview, matchKind: "Tag"))
            }
        }
        return results
    }

    // MARK: Semantic

    private func semanticSearch(_ query: String) -> [Result] {
        guard semanticIndex.isAvailable else { return keywordSearch(query) }
        let all = (try? noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)) ?? []
        semanticIndex.ensureIndexed(all)

        let notesByID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let matches = semanticIndex.search(query: query, in: nil, limit: 30)

        var seen = Set<UUID>()
        var results: [Result] = []
        for match in matches where match.score > 0 {
            guard let note = notesByID[match.noteID], !seen.contains(match.noteID) else { continue }
            seen.insert(match.noteID)
            results.append(Result(id: note.id, note: note, snippet: "…\(match.text)…", matchKind: "Semantic"))
        }
        return results
    }

    // MARK: Snippet

    private func snippet(_ note: Note, _ query: String) -> String {
        let content = note.content
        guard let range = content.range(of: query, options: .caseInsensitive) else {
            return note.contentPreview
        }
        let start = content.index(range.lowerBound, offsetBy: -40, limitedBy: content.startIndex) ?? content.startIndex
        let end = content.index(range.upperBound, offsetBy: 80, limitedBy: content.endIndex) ?? content.endIndex
        let fragment = content[start..<end].replacingOccurrences(of: "\n", with: " ")
        return "…\(fragment)…"
    }
}
