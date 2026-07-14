//
//  StructuralBlockViews.swift
//  NoteAI
//
//  Non-text structural blocks: table of contents, breadcrumb, and page links.
//

import SwiftUI
import SwiftData

struct TableOfContentsBlockView: View {
    let vm: BlockEditorViewModel
    var onSelect: (NoteBlock) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Label("Table of Contents", systemImage: "list.bullet.indent")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            if vm.headings.isEmpty {
                Text("Add headings to build an outline")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }
            ForEach(vm.headings) { heading in
                Button {
                    onSelect(heading)
                } label: {
                    Text(heading.text.isEmpty ? "Untitled" : heading.text)
                        .font(.subheadline)
                        .foregroundStyle(.tint)
                        .padding(.leading, indent(for: heading.type))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private func indent(for type: BlockType) -> CGFloat {
        switch type {
        case .heading1: return 0
        case .heading2: return 14
        case .heading3: return 28
        default: return 42
        }
    }
}

struct BreadcrumbBlockView: View {
    let note: Note
    var onOpen: (Note) -> Void

    var body: some View {
        let chain = ancestors()
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: "arrow.turn.left.up").foregroundStyle(.secondary)
            if chain.isEmpty {
                Text(note.displayTitle).foregroundStyle(.secondary)
            } else {
                ForEach(Array(chain.enumerated()), id: \.element.id) { index, ancestor in
                    Button { onOpen(ancestor) } label: {
                        Text(ancestor.displayTitle).lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    Text("›").foregroundStyle(.tertiary)
                    if index == chain.count - 1 {
                        Text(note.displayTitle).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            Spacer()
        }
        .font(.footnote)
    }

    private func ancestors() -> [Note] {
        var result: [Note] = []
        var current = note.parent
        while let node = current {
            result.insert(node, at: 0)
            current = node.parent
        }
        return result
    }
}

struct PageLinkBlockView: View {
    @Bindable var block: NoteBlock
    let vm: BlockEditorViewModel
    var onOpen: (Note) -> Void

    @State private var isPickingNote = false

    var body: some View {
        Group {
            if let target = vm.linkedNote(for: block) {
                Button { onOpen(target) } label: {
                    HStack(spacing: DS.Spacing.sm) {
                        Image(systemName: block.type == .page ? "doc.text.fill" : "link")
                            .foregroundStyle(.tint)
                        Text(target.displayTitle).foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                unlinked
            }
        }
        .padding(DS.Spacing.sm)
        .sheet(isPresented: $isPickingNote) {
            NotePickerView { selected in
                vm.linkExistingNote(selected, on: block)
            }
        }
    }

    @ViewBuilder
    private var unlinked: some View {
        if block.type == .page {
            Button {
                let child = vm.createLinkedPage(for: block)
                onOpen(child)
            } label: {
                Label("Create sub-page", systemImage: "doc.badge.plus").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                isPickingNote = true
            } label: {
                Label("Link to a page", systemImage: "link.badge.plus").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}

/// A simple searchable picker of active notes.
struct NotePickerView: View {
    var onSelect: (Note) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(
        filter: #Predicate<Note> { $0.statusRaw == "active" },
        sort: \Note.updatedAt,
        order: .reverse
    )
    private var notes: [Note]
    @State private var query = ""

    private var filtered: [Note] {
        guard !query.isEmpty else { return notes }
        return notes.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.content.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { note in
                Button {
                    onSelect(note)
                    dismiss()
                } label: {
                    Text(note.displayTitle).foregroundStyle(.primary)
                }
            }
            .searchable(text: $query, prompt: "Find a page")
            .navigationTitle("Link to Page")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
