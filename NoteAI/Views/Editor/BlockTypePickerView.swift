//
//  BlockTypePickerView.swift
//  NoteAI
//
//  The slash "/" insert-block menu. Presented when the user types "/" in an
//  empty block; picking a type converts that block.
//

import SwiftUI

struct BlockTypePickerView: View {
    var onSelect: (BlockType) -> Void
    var onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss

    private let groups: [(String, [BlockType])] = [
        ("Basic", [.paragraph, .heading1, .heading2, .heading3]),
        ("Lists", [.bulleted, .numbered, .todo]),
        ("Blocks", [.quote, .callout, .code, .divider])
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups, id: \.0) { group in
                    Section(group.0) {
                        ForEach(group.1) { type in
                            Button {
                                onSelect(type)
                                dismiss()
                            } label: {
                                Label {
                                    Text(type.displayName).foregroundStyle(.primary)
                                } icon: {
                                    Image(systemName: type.systemImage)
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Insert Block")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                }
            }
            .adaptiveSheetDetents()
        }
    }
}
