//
//  SidebarView.swift
//  NoteAI
//
//  Primary navigation: smart lists, user folders and tags. Folders and tags use
//  `@Query` so the sidebar stays live as the store changes; mutations are routed
//  through the repositories on `AppEnvironment`.
//

import SwiftUI
import SwiftData

struct SidebarView: View {
    @Binding var selectedScope: NoteScope?

    @Environment(AppEnvironment.self) private var appEnv

    @Query(filter: #Predicate<Folder> { $0.parent == nil }, sort: \Folder.sortIndex)
    private var folders: [Folder]

    @Query(sort: \Tag.name)
    private var tags: [Tag]

    @State private var isPresentingNewFolder = false
    @State private var newFolderName = ""
    @State private var isPresentingSettings = false
    @State private var isPresentingChat = false
    @State private var isPresentingSearch = false

    var body: some View {
        List(selection: $selectedScope) {
            Section("Library") {
                scopeRow(.all, title: "All Notes", tint: .accentColor)
                scopeRow(.favorites, title: "Favorites", tint: .yellow)
                scopeRow(.recent, title: "Recent", tint: .blue)
            }

            Section("Folders") {
                if folders.isEmpty {
                    Text("No folders yet")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(folders) { folder in
                    folderRow(folder)
                }
            }

            if !tags.isEmpty {
                Section("Tags") {
                    ForEach(tags) { tag in
                        tagRow(tag)
                    }
                }
            }

            Section {
                scopeRow(.archived, title: "Archive", tint: .gray)
                scopeRow(.trash, title: "Trash", tint: .red)
            }
        }
        .navigationTitle("Aether")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    newFolderName = ""
                    isPresentingNewFolder = true
                } label: {
                    Label("New Folder", systemImage: "folder.badge.plus")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingChat = true
                } label: {
                    Label("AI Chat", systemImage: "sparkles")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingSearch = true
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
            }
            ToolbarItem(placement: settingsPlacement) {
                Button {
                    isPresentingSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .sheet(isPresented: $isPresentingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $isPresentingChat) {
            ChatView()
        }
        .sheet(isPresented: $isPresentingSearch) {
            SearchView()
        }
        .alert("New Folder", isPresented: $isPresentingNewFolder) {
            TextField("Folder name", text: $newFolderName)
            Button("Cancel", role: .cancel) { }
            Button("Create") { createFolder() }
        } message: {
            Text("Give your folder a name.")
        }
    }

    // MARK: Rows

    private func scopeRow(_ scope: NoteScope, title: String, tint: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: scope.systemImage)
                .foregroundStyle(tint)
        }
        .tag(scope)
    }

    private func folderRow(_ folder: Folder) -> some View {
        Label {
            HStack {
                Text(folder.name)
                Spacer()
                Text("\(folder.activeNoteCount)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        } icon: {
            Image(systemName: folder.iconName)
                .foregroundStyle((folder.color?.color) ?? .accentColor)
        }
        .tag(NoteScope.folder(folder.id))
        .contextMenu {
            Button(role: .destructive) {
                appEnv.folderRepository.delete(folder)
            } label: {
                Label("Delete Folder", systemImage: "trash")
            }
        }
    }

    private func tagRow(_ tag: Tag) -> some View {
        Label {
            Text(tag.name)
        } icon: {
            Image(systemName: "number")
                .foregroundStyle((tag.color?.color) ?? .secondary)
        }
        .tag(NoteScope.tag(tag.id))
        .contextMenu {
            Button(role: .destructive) {
                appEnv.tagRepository.delete(tag)
            } label: {
                Label("Delete Tag", systemImage: "trash")
            }
        }
    }

    private var settingsPlacement: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .automatic
        #endif
    }

    // MARK: Actions

    private func createFolder() {
        let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let folder = appEnv.folderRepository.createFolder(name: name, parent: nil)
        selectedScope = .folder(folder.id)
    }
}

#Preview {
    NavigationStack {
        SidebarView(selectedScope: .constant(.all))
            .environment(AppEnvironment.preview())
            .modelContainer(PreviewData.container)
    }
}
