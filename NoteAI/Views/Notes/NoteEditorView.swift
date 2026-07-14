//
//  NoteEditorView.swift
//  NoteAI
//
//  The note editing surface: a title field plus a block-based document editor
//  (headings, lists, to-dos, quotes, callouts, code, dividers) with a slash
//  insert menu. AI actions run on the note and their results are applied back
//  into the block document.
//

import SwiftUI
import SwiftData

struct NoteEditorView: View {
    let note: Note

    @Environment(AppEnvironment.self) private var appEnv
    @State private var model: NoteEditorViewModel?
    @State private var blockVM: BlockEditorViewModel?
    @State private var isShowingInspector = false
    @State private var aiAction: AIAction?
    @State private var openedNote: Note?

    var body: some View {
        @Bindable var note = note

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if let parent = note.parent {
                    Button {
                        openedNote = parent
                    } label: {
                        Label(parent.displayTitle, systemImage: "chevron.left")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                TextField("Title", text: $note.title, axis: .vertical)
                    .font(.largeTitle.bold())
                    .sentenceCapitalization()
                    .onChange(of: note.title) { model?.contentDidChange() }

                if !note.tags.isEmpty {
                    FlowRow(spacing: DS.Spacing.sm) {
                        ForEach(note.tags) { tag in
                            TagChipView(tag: tag)
                        }
                    }
                }

                Divider()

                if let blockVM {
                    BlockEditorView(vm: blockVM) { openedNote = $0 }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }

                NotePagesLinksView(note: note) { openedNote = $0 }
            }
            .padding(DS.Spacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(note.displayTitle)
        .inlineNavigationTitle()
        .toolbar { toolbarContent }
        .safeAreaInset(edge: .bottom) { statusBar }
        .sheet(isPresented: $isShowingInspector) {
            if let model {
                NoteInspectorView(note: note, model: model)
            }
        }
        .sheet(item: $aiAction) { action in
            AIActionResultView(action: action, input: note.content) { mode, text in
                applyResult(mode, text)
            }
        }
        .sheet(item: $openedNote) { linked in
            NavigationStack {
                NoteEditorView(note: linked)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { openedNote = nil }
                        }
                    }
            }
        }
        .task {
            if model == nil {
                model = NoteEditorViewModel(
                    note: note,
                    repository: appEnv.noteRepository,
                    tagRepository: appEnv.tagRepository
                )
            }
            if blockVM == nil {
                blockVM = BlockEditorViewModel(
                    note: note,
                    repository: appEnv.blockRepository,
                    noteRepository: appEnv.noteRepository
                )
            }
        }
        .onDisappear {
            blockVM?.flush()
            model?.saveNow()
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                ForEach(AIAction.menuGroups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.actions) { action in
                            Button {
                                blockVM?.flush()
                                aiAction = action
                            } label: {
                                Label(action.title, systemImage: action.systemImage)
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "sparkles")
            }

            Button {
                model?.togglePin()
            } label: {
                Image(systemName: note.isPinned ? "pin.fill" : "pin")
            }
            .tint(note.isPinned ? .orange : nil)

            Button {
                model?.toggleFavorite()
            } label: {
                Image(systemName: note.isFavorite ? "star.fill" : "star")
            }
            .tint(note.isFavorite ? .yellow : nil)

            Button {
                isShowingInspector = true
            } label: {
                Image(systemName: "info.circle")
            }
        }
    }

    private var statusBar: some View {
        HStack(spacing: DS.Spacing.sm) {
            Text("\(note.wordCount) words")
            Spacer()
            if model?.didSaveRecently == true {
                Label("Saved", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .transition(.opacity)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .background(.bar)
        .animation(.easeInOut(duration: DS.Duration.quick), value: model?.didSaveRecently)
    }

    // MARK: AI result application

    private func applyResult(_ mode: AIAction.ApplyMode, _ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch mode {
        case .replace:
            blockVM?.replaceAllText(with: trimmed)
        case .append:
            blockVM?.appendParagraphs(from: trimmed)
        case .title:
            note.title = String(trimmed.prefix(120))
            model?.contentDidChange()
        }
    }
}

#Preview {
    let note = Note(title: "Sample Note", content: "This is a preview note.\nEdit me.")
    return NavigationStack {
        NoteEditorView(note: note)
            .environment(AppEnvironment.preview())
            .modelContainer(PreviewData.container)
    }
}
