//
//  SearchView.swift
//  NoteAI
//
//  Global search across all notes with keyword and on-device semantic modes.
//  Selecting a result opens the note in the editor.
//

import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss
    @State private var vm: SearchViewModel?

    var body: some View {
        NavigationStack {
            Group {
                if let vm {
                    content(vm)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Search")
            .inlineNavigationTitle()
            .navigationDestination(for: Note.self) { note in
                NoteEditorView(note: note)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            if vm == nil {
                let service = SearchService(noteRepository: appEnv.noteRepository, semanticIndex: appEnv.semanticIndex)
                vm = SearchViewModel(service: service)
            }
        }
    }

    @ViewBuilder
    private func content(_ vm: SearchViewModel) -> some View {
        @Bindable var vm = vm
        VStack(spacing: 0) {
            if vm.semanticAvailable {
                Picker("Mode", selection: $vm.mode) {
                    ForEach(SearchService.Mode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(DS.Spacing.md)
            }

            List(vm.results) { result in
                NavigationLink(value: result.note) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        HStack {
                            Text(result.note.displayTitle).font(.headline).lineLimit(1)
                            Spacer()
                            Text(result.matchKind)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                        }
                        Text(result.snippet)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if vm.query.isEmpty {
                    ContentUnavailableView("Search Your Notes", systemImage: "magnifyingglass",
                                           description: Text(vm.semanticAvailable
                                               ? "Find notes by keyword, or switch to Semantic to search by meaning."
                                               : "Find notes by title, content or tag."))
                } else if vm.results.isEmpty && !vm.isSearching {
                    ContentUnavailableView.search(text: vm.query)
                }
            }
        }
        .searchable(text: $vm.query, prompt: "Search notes")
    }
}
