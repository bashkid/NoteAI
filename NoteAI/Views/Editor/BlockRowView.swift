//
//  BlockRowView.swift
//  NoteAI
//
//  Renders and edits a single note block, dispatching by type to text, media,
//  bookmark, web-rendered (equation/mermaid) and structural (ToC / breadcrumb /
//  page link) presentations.
//

import SwiftUI

struct BlockRowView: View {
    @Bindable var block: NoteBlock
    let vm: BlockEditorViewModel
    @FocusState.Binding var focused: UUID?
    var onOpenNote: (Note) -> Void

    var body: some View {
        content
            .contextMenu { contextMenu }
    }

    @ViewBuilder
    private var content: some View {
        switch block.type {
        case .divider:
            Divider().padding(.vertical, DS.Spacing.sm)
        case .image, .video, .audio, .file:
            MediaBlockView(block: block, vm: vm)
        case .bookmark:
            BookmarkBlockView(block: block, vm: vm)
        case .equation, .mermaid:
            WebRenderBlockView(block: block, vm: vm, focused: $focused)
        case .tableOfContents:
            TableOfContentsBlockView(vm: vm) { focused = $0.id }
        case .breadcrumb:
            BreadcrumbBlockView(note: vm.note, onOpen: onOpenNote)
        case .page, .linkToPage:
            PageLinkBlockView(block: block, vm: vm, onOpen: onOpenNote)
        default:
            textRow
        }
    }

    // MARK: Text row

    private var textRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
            leadingAffordance
            editor
        }
        .padding(.vertical, rowVerticalPadding)
        .modifier(BlockBackground(type: block.type, color: block.color))
    }

    @ViewBuilder
    private var leadingAffordance: some View {
        switch block.type {
        case .bulleted:
            Text("•").foregroundStyle(.secondary).frame(width: 18)
        case .numbered:
            Text("\(vm.displayNumber(for: block)).").foregroundStyle(.secondary).frame(minWidth: 20, alignment: .trailing)
        case .todo:
            Button { vm.toggleCheck(block) } label: {
                Image(systemName: block.isChecked ? "checkmark.square.fill" : "square")
                    .foregroundStyle(block.isChecked ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
        case .toggle, .toggleHeading:
            Button { block.isCollapsed.toggle() } label: {
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(block.isCollapsed ? 0 : 90))
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .frame(width: 18)
        case .callout:
            Image(systemName: "lightbulb.fill").foregroundStyle(.yellow).frame(width: 20)
        default:
            EmptyView()
        }
    }

    private var editor: some View {
        TextField(block.type.placeholder, text: $block.text, axis: .vertical)
            .font(block.type.font)
            .foregroundStyle((block.type == .todo && block.isChecked) ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
            .strikethrough(block.type == .todo && block.isChecked)
            .focused($focused, equals: block.id)
            .onChange(of: block.text) { vm.textDidChange(in: block) }
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rowVerticalPadding: CGFloat {
        switch block.type {
        case .heading1, .heading2, .heading3, .heading4, .toggleHeading: return DS.Spacing.sm
        default: return DS.Spacing.xxs
        }
    }

    // MARK: Context menu

    @ViewBuilder
    private var contextMenu: some View {
        Menu("Turn Into") {
            ForEach(BlockType.Category.allCases) { category in
                Section(category.rawValue) {
                    ForEach(BlockType.allCases.filter { $0.category == category }) { type in
                        Button { vm.convert(block, to: type) } label: {
                            Label(type.displayName, systemImage: type.systemImage)
                        }
                    }
                }
            }
        }
        Button { vm.moveUp(block) } label: { Label("Move Up", systemImage: "arrow.up") }
        Button { vm.moveDown(block) } label: { Label("Move Down", systemImage: "arrow.down") }
        Divider()
        Button(role: .destructive) { vm.delete(block) } label: { Label("Delete", systemImage: "trash") }
    }
}

/// Applies per-type container styling (code / quote / callout).
private struct BlockBackground: ViewModifier {
    let type: BlockType
    let color: PaletteColor?

    func body(content: Content) -> some View {
        switch type {
        case .code:
            content
                .padding(DS.Spacing.sm)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: DS.Radius.sm))
        case .quote:
            content
                .padding(.leading, DS.Spacing.md)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1).fill(.secondary).frame(width: 3)
                }
        case .callout:
            content
                .padding(DS.Spacing.md)
                .background((color?.color ?? .yellow).opacity(0.14), in: RoundedRectangle(cornerRadius: DS.Radius.md))
        default:
            content
        }
    }
}
