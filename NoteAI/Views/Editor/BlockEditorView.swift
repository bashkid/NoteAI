//
//  BlockEditorView.swift
//  NoteAI
//
//  Renders a note's block document and hosts the slash "insert block" picker.
//  The view model is owned by the parent editor so AI actions can mutate blocks.
//

import SwiftUI

struct BlockEditorView: View {
    let vm: BlockEditorViewModel
    var onOpenNote: (Note) -> Void
    @FocusState private var focused: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(vm.blocks) { block in
                BlockRowView(block: block, vm: vm, focused: $focused, onOpenNote: onOpenNote)
            }

            Button {
                vm.appendParagraphAndFocus()
            } label: {
                Label("Add block", systemImage: "plus")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.vertical, DS.Spacing.md)
        }
        .onChange(of: vm.focusedBlockID) { _, newValue in
            if focused != newValue { focused = newValue }
        }
        .onChange(of: focused) { _, newValue in
            if vm.focusedBlockID != newValue { vm.focusedBlockID = newValue }
        }
        .sheet(isPresented: slashPresented) {
            BlockTypePickerView { type in
                if let id = vm.slashTargetID { vm.applySlash(type, to: id) }
            } onCancel: {
                vm.cancelSlash()
            }
        }
    }

    private var slashPresented: Binding<Bool> {
        Binding(
            get: { vm.slashTargetID != nil },
            set: { presented in if !presented { vm.cancelSlash() } }
        )
    }
}
