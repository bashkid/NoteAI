//
//  NoteEditorView.swift
//  NoteAI
//
//  The note editing surface: a title field plus a rich-text body backed by an
//  `AttributedString`. Supports bold, italic, underline and strikethrough via a
//  keyboard formatting bar (and the system edit menu), with debounced autosave.
//  The full block editor (headings, checklists, tables, callouts, …) builds on
//  this in Phase 3.
//

import SwiftUI
import SwiftData

struct NoteEditorView: View {
    let note: Note

    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.fontResolutionContext) private var fontContext

    @State private var model: NoteEditorViewModel?
    @State private var isShowingInspector = false
    @State private var aiAction: AIAction?

    @State private var attributed: AttributedString
    @State private var selection = AttributedTextSelection()

    init(note: Note) {
        self.note = note
        _attributed = State(initialValue: NoteEditorView.initialContent(for: note))
    }

    /// Seed the editor from stored rich text, falling back to plain content.
    private static func initialContent(for note: Note) -> AttributedString {
        if let data = note.richContentData, let decoded = RichTextCodec.decode(data) {
            return decoded
        }
        return AttributedString(note.content)
    }

    var body: some View {
        @Bindable var note = note

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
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

                TextEditor(text: $attributed, selection: $selection)
                    .font(.body)
                    .frame(minHeight: 320)
                    .scrollDisabled(true)
                    .overlay(alignment: .topLeading) {
                        if attributed.characters.isEmpty {
                            Text("Start writing…")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .onChange(of: attributed) { _, newValue in
                        model?.updateContent(newValue)
                    }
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
            AIActionResultView(action: action, input: String(attributed.characters)) { mode, text in
                applyResult(mode, text)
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
        }
        .onDisappear { model?.saveNow() }
    }

    // MARK: Toolbars

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                ForEach(AIAction.menuGroups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.actions) { action in
                            Button {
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

        #if os(iOS)
        ToolbarItemGroup(placement: .keyboard) {
            formatButton("Bold", systemImage: "bold", isActive: isBoldActive, action: toggleBold)
            formatButton("Italic", systemImage: "italic", isActive: isItalicActive, action: toggleItalic)
            formatButton("Underline", systemImage: "underline", isActive: isUnderlineActive, action: toggleUnderline)
            formatButton("Strikethrough", systemImage: "strikethrough", isActive: isStrikethroughActive, action: toggleStrikethrough)
            Spacer()
            Button("Clear Formatting", systemImage: "eraser", action: clearFormatting)
                .labelStyle(.iconOnly)
        }
        #endif
    }

    private func formatButton(_ title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
        }
        .tint(isActive ? .accentColor : .primary)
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

    // MARK: Formatting state

    private var typingAttributes: AttributeContainer {
        selection.typingAttributes(in: attributed)
    }

    private var isBoldActive: Bool {
        (typingAttributes.font ?? .default).resolve(in: fontContext).isBold
    }

    private var isItalicActive: Bool {
        (typingAttributes.font ?? .default).resolve(in: fontContext).isItalic
    }

    private var isUnderlineActive: Bool {
        typingAttributes.underlineStyle != nil
    }

    private var isStrikethroughActive: Bool {
        typingAttributes.strikethroughStyle != nil
    }

    // MARK: Formatting actions

    private func toggleBold() {
        let target = !isBoldActive
        attributed.transformAttributes(in: &selection) { container in
            container.font = (container.font ?? .default).bold(target)
        }
    }

    private func toggleItalic() {
        let target = !isItalicActive
        attributed.transformAttributes(in: &selection) { container in
            container.font = (container.font ?? .default).italic(target)
        }
    }

    private func toggleUnderline() {
        let target: Text.LineStyle? = isUnderlineActive ? nil : .single
        attributed.transformAttributes(in: &selection) { container in
            container.underlineStyle = target
        }
    }

    private func toggleStrikethrough() {
        let target: Text.LineStyle? = isStrikethroughActive ? nil : .single
        attributed.transformAttributes(in: &selection) { container in
            container.strikethroughStyle = target
        }
    }

    private func clearFormatting() {
        attributed.transformAttributes(in: &selection) { container in
            container.font = .default
            container.underlineStyle = nil
            container.strikethroughStyle = nil
            container.foregroundColor = nil
        }
    }

    // MARK: AI result application

    private func applyResult(_ mode: AIAction.ApplyMode, _ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch mode {
        case .replace:
            attributed = AttributedString(trimmed)
        case .append:
            let existing = String(attributed.characters)
            let joined = existing.isEmpty ? trimmed : existing + "\n\n" + trimmed
            attributed = AttributedString(joined)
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
