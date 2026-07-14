//
//  BlockTypePickerView.swift
//  NoteAI
//
//  The slash "/" insert-block menu, organized into Basic / Media / Advanced
//  categories. Picking a type converts the current empty block.
//

import SwiftUI

struct BlockTypePickerView: View {
    var onSelect: (BlockType) -> Void
    var onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filteredCategories: [(BlockType.Category, [BlockType])] {
        BlockType.Category.allCases.compactMap { category in
            let types = BlockType.allCases.filter { type in
                type.category == category &&
                (query.isEmpty || type.displayName.localizedCaseInsensitiveContains(query))
            }
            return types.isEmpty ? nil : (category, types)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredCategories, id: \.0) { category, types in
                    Section(category.rawValue) {
                        ForEach(types) { type in
                            Button {
                                onSelect(type)
                                dismiss()
                            } label: {
                                Label {
                                    Text(type.displayName).foregroundStyle(.primary)
                                } icon: {
                                    Image(systemName: type.systemImage).foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Filter blocks")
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
