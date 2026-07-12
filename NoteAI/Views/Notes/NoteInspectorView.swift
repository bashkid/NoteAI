//
//  NoteInspectorView.swift
//  NoteAI
//
//  Metadata editor for a note: color, folder, tags and quick info. Presented as
//  a sheet from the editor.
//

import SwiftUI
import SwiftData

struct NoteInspectorView: View {
    @Bindable var note: Note
    let model: NoteEditorViewModel

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Folder.name) private var folders: [Folder]

    @State private var newTagText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Color") {
                    colorPicker
                }

                Section("Folder") {
                    Picker("Folder", selection: folderSelection) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(folders) { folder in
                            Text(folder.name).tag(Optional(folder.id))
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("Tags") {
                    if !note.tags.isEmpty {
                        FlowRow(spacing: DS.Spacing.sm) {
                            ForEach(note.tags) { tag in
                                TagChipView(tag: tag) {
                                    model.removeTag(tag)
                                }
                            }
                        }
                    }
                    HStack {
                        TextField("Add tag", text: $newTagText)
                            .autocapitalizationDisabled()
                            .autocorrectionDisabled()
                            .onSubmit(commitTag)
                        Button("Add", action: commitTag)
                            .disabled(newTagText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Section("Info") {
                    LabeledContent("Words", value: "\(note.wordCount)")
                    LabeledContent("Characters", value: "\(note.content.count)")
                    LabeledContent("Created", value: note.createdAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Modified", value: note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                }
            }
            .navigationTitle("Details")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .adaptiveSheetDetents()
    }

    private var colorPicker: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: DS.Spacing.md) {
            noColorSwatch
            ForEach(PaletteColor.allCases) { palette in
                Circle()
                    .fill(palette.color)
                    .frame(width: 30, height: 30)
                    .overlay {
                        if note.color == palette {
                            Image(systemName: "checkmark")
                                .font(.caption.bold())
                                .foregroundStyle(.white)
                        }
                    }
                    .onTapGesture { model.setColor(palette) }
            }
        }
        .padding(.vertical, DS.Spacing.xs)
    }

    private var noColorSwatch: some View {
        Circle()
            .strokeBorder(Color.secondary, lineWidth: 1)
            .frame(width: 30, height: 30)
            .overlay {
                Image(systemName: note.color == nil ? "checkmark" : "slash.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .onTapGesture { model.setColor(nil) }
    }

    private var folderSelection: Binding<UUID?> {
        Binding(
            get: { note.folder?.id },
            set: { newID in
                let folder = folders.first { $0.id == newID }
                model.moveTo(folder: folder)
            }
        )
    }

    private func commitTag() {
        model.addTag(named: newTagText)
        newTagText = ""
    }
}
