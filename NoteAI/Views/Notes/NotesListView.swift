//
//  NotesListView.swift
//  NoteAI
//
//  Lists the notes for a scope with search, sort, sectioned pinned notes, swipe
//  actions and context menus. Selection drives the detail editor.
//

import SwiftUI
import SwiftData

struct NotesListView: View {
    let scope: NoteScope
    @Binding var selectedNote: Note?

    @Environment(AppEnvironment.self) private var appEnv
    @State private var model: NotesListViewModel
    @State private var isPresentingVoiceNote = false

    init(scope: NoteScope, selectedNote: Binding<Note?>) {
        self.scope = scope
        _selectedNote = selectedNote
        _model = State(initialValue: NotesListViewModel(scope: scope))
    }

    var body: some View {
        @Bindable var model = model

        List(selection: $selectedNote) {
            if !model.pinnedNotes.isEmpty {
                Section("Pinned") {
                    ForEach(model.pinnedNotes) { note in
                        row(for: note)
                    }
                }
            }

            Section(model.pinnedNotes.isEmpty ? "" : "Notes") {
                ForEach(model.otherNotes) { note in
                    row(for: note)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(navigationTitle)
        .inlineNavigationTitle()
        .searchable(text: $model.searchText, prompt: "Search notes")
        .overlay {
            if model.isEmpty {
                emptyState
            }
        }
        .toolbar { toolbarContent }
        .sheet(isPresented: $isPresentingVoiceNote) {
            VoiceNoteView(folder: folderForNewNote()) { note in
                model.load()
                selectedNote = note
            }
        }
        .task { model.configure(repository: appEnv.noteRepository) }
        .onAppear { model.load() }
    }

    // MARK: Rows

    @ViewBuilder
    private func row(for note: Note) -> some View {
        NoteRowView(note: note)
            .tag(note)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if scope == .trash {
                    Button(role: .destructive) {
                        deleteAndClearSelection(note)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    Button {
                        model.restore(note)
                    } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    .tint(.blue)
                } else {
                    Button(role: .destructive) {
                        trashAndClearSelection(note)
                    } label: {
                        Label("Trash", systemImage: "trash")
                    }
                    Button {
                        model.togglePin(note)
                    } label: {
                        Label(note.isPinned ? "Unpin" : "Pin", systemImage: "pin")
                    }
                    .tint(.orange)
                }
            }
            .swipeActions(edge: .leading) {
                if scope != .trash {
                    Button {
                        model.toggleFavorite(note)
                    } label: {
                        Label("Favorite", systemImage: note.isFavorite ? "star.slash" : "star")
                    }
                    .tint(.yellow)
                }
            }
            .contextMenu { contextMenu(for: note) }
    }

    @ViewBuilder
    private func contextMenu(for note: Note) -> some View {
        if scope == .trash {
            Button { model.restore(note) } label: { Label("Restore", systemImage: "arrow.uturn.backward") }
            Button(role: .destructive) { deleteAndClearSelection(note) } label: { Label("Delete Permanently", systemImage: "trash") }
        } else if scope == .archived {
            Button { model.unarchive(note) } label: { Label("Unarchive", systemImage: "tray.and.arrow.up") }
            Button(role: .destructive) { trashAndClearSelection(note) } label: { Label("Move to Trash", systemImage: "trash") }
        } else {
            Button { model.togglePin(note) } label: { Label(note.isPinned ? "Unpin" : "Pin", systemImage: "pin") }
            Button { model.toggleFavorite(note) } label: { Label(note.isFavorite ? "Remove Favorite" : "Favorite", systemImage: "star") }
            Button { model.duplicate(note) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button { model.archive(note) } label: { Label("Archive", systemImage: "archivebox") }
            Divider()
            Button(role: .destructive) { trashAndClearSelection(note) } label: { Label("Move to Trash", systemImage: "trash") }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Picker("Sort", selection: $model.sort) {
                    ForEach(NoteSortOrder.allCases) { order in
                        Text(order.displayName).tag(order)
                    }
                }
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
            }
        }

        if scope == .trash {
            ToolbarItem(placement: .primaryAction) {
                Button(role: .destructive) {
                    model.emptyTrash()
                    selectedNote = nil
                } label: {
                    Label("Empty Trash", systemImage: "trash.slash")
                }
                .disabled(model.isEmpty)
            }
        } else {
            if scope != .archived {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingVoiceNote = true
                    } label: {
                        Label("Voice Note", systemImage: "mic")
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    createNote()
                } label: {
                    Label("New Note", systemImage: "square.and.pencil")
                }
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        ContentUnavailableView {
            Label(emptyTitle, systemImage: scope.systemImage)
        } description: {
            Text(emptyDescription)
        } actions: {
            if scope != .trash && scope != .archived {
                Button {
                    createNote()
                } label: {
                    Text("Create Note")
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: Actions

    private func createNote() {
        let folder = folderForNewNote()
        if let note = model.createNote(in: folder) {
            selectedNote = note
        }
    }

    /// New notes created inside a folder scope land in that folder.
    private func folderForNewNote() -> Folder? {
        guard case let .folder(id) = scope else { return nil }
        return try? appEnv.folderRepository.allFolders().first { $0.id == id }
    }

    private func trashAndClearSelection(_ note: Note) {
        if selectedNote == note { selectedNote = nil }
        model.moveToTrash(note)
    }

    private func deleteAndClearSelection(_ note: Note) {
        if selectedNote == note { selectedNote = nil }
        model.deletePermanently(note)
    }

    // MARK: Text

    private var navigationTitle: String {
        switch scope {
        case .folder:
            return currentFolderName ?? "Folder"
        case .tag(let id):
            return (try? appEnv.tagRepository.allTags().first { $0.id == id }?.displayName) ?? "Tag"
        default:
            return scope.title
        }
    }

    private var currentFolderName: String? {
        guard case let .folder(id) = scope else { return nil }
        return try? appEnv.folderRepository.allFolders().first { $0.id == id }?.name
    }

    private var emptyTitle: String {
        switch scope {
        case .trash: return "Trash is Empty"
        case .archived: return "No Archived Notes"
        case .favorites: return "No Favorites Yet"
        default: return model.searchText.isEmpty ? "No Notes" : "No Results"
        }
    }

    private var emptyDescription: String {
        switch scope {
        case .trash: return "Notes you delete will appear here."
        case .archived: return "Archived notes are hidden from your main lists."
        case .favorites: return "Mark notes as favorites to find them quickly."
        default:
            return model.searchText.isEmpty
                ? "Tap the compose button to write your first note."
                : "No notes match “\(model.searchText)”."
        }
    }
}

#Preview {
    NavigationStack {
        NotesListView(scope: .all, selectedNote: .constant(nil))
            .environment(AppEnvironment.preview())
            .modelContainer(PreviewData.container)
    }
}
