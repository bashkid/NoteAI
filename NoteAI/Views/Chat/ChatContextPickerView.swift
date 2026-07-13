//
//  ChatContextPickerView.swift
//  NoteAI
//
//  Lets the user explicitly choose which notes the assistant may use as context
//  — either the entire library or a specific selection. Privacy by design:
//  nothing is shared until the user picks it.
//

import SwiftUI
import SwiftData

struct ChatContextPickerView: View {
    let session: ChatSession
    var onSave: (_ noteIDs: [UUID], _ useLibrary: Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    @Query(
        filter: #Predicate<Note> { $0.statusRaw == "active" },
        sort: \Note.updatedAt,
        order: .reverse
    )
    private var notes: [Note]

    @State private var useLibrary = false
    @State private var selected: Set<UUID> = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Use entire library", isOn: $useLibrary)
                } footer: {
                    Text("When on, the assistant can reference all of your notes.")
                }

                if !useLibrary {
                    Section("Notes") {
                        if notes.isEmpty {
                            Text("No notes yet").foregroundStyle(.secondary)
                        }
                        ForEach(notes) { note in
                            Button {
                                toggle(note.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(note.displayTitle).foregroundStyle(.primary).lineLimit(1)
                                        Text(note.contentPreview).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    if selected.contains(note.id) {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Chat Context")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(Array(selected), useLibrary)
                        dismiss()
                    }
                }
            }
            .onAppear {
                useLibrary = session.useEntireLibrary
                selected = Set(session.contextNoteIDs)
            }
        }
    }

    private func toggle(_ id: UUID) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }
}
