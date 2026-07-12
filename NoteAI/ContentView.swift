//
//  ContentView.swift
//  NoteAI
//
//  Root of the UI. A three-column layout: sidebar (scopes / folders / tags),
//  the notes list for the selected scope, and the note editor as the detail.
//  Collapses gracefully to a navigation stack on iPhone.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var selectedScope: NoteScope? = .all
    @State private var selectedNote: Note?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(selectedScope: $selectedScope)
        } content: {
            if let selectedScope {
                NotesListView(scope: selectedScope, selectedNote: $selectedNote)
                    .id(selectedScope)
            } else {
                ContentUnavailableView(
                    "Select a Section",
                    systemImage: "sidebar.left",
                    description: Text("Choose a section from the sidebar to see its notes.")
                )
            }
        } detail: {
            if let selectedNote {
                NoteEditorView(note: selectedNote)
                    .id(selectedNote.id)
            } else {
                ContentUnavailableView(
                    "No Note Selected",
                    systemImage: "note.text",
                    description: Text("Select a note or create a new one to start writing.")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        // Clear a stale detail selection when switching scopes.
        .onChange(of: selectedScope) { selectedNote = nil }
    }
}

#Preview {
    ContentView()
        .environment(AppEnvironment.preview())
        .modelContainer(PreviewData.container)
}
