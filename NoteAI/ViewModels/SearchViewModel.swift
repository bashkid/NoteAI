//
//  SearchViewModel.swift
//  NoteAI
//
//  Debounced query state for global search, delegating ranking to SearchService.
//

import Foundation
import Observation

@MainActor
@Observable
final class SearchViewModel {
    var query = "" {
        didSet { scheduleSearch() }
    }
    var mode: SearchService.Mode = .keyword {
        didSet { runSearch() }
    }

    private(set) var results: [SearchService.Result] = []
    private(set) var isSearching = false

    private let service: SearchService
    private var searchTask: Task<Void, Never>?

    init(service: SearchService) {
        self.service = service
    }

    var semanticAvailable: Bool { service.semanticAvailable }

    private func scheduleSearch() {
        searchTask?.cancel()
        let current = query
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled, current == self.query else { return }
            self.runSearch()
        }
    }

    private func runSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            return
        }
        isSearching = true
        results = service.search(trimmed, mode: mode)
        isSearching = false
    }
}
