//
//  TagChipView.swift
//  NoteAI
//
//  A small pill representing a tag, optionally with a remove affordance.
//

import SwiftUI

struct TagChipView: View {
    let tag: Tag
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: DS.Spacing.xs) {
            Text(tag.displayName)
                .font(.caption)
                .fontWeight(.medium)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xs)
        .foregroundStyle((tag.color?.color) ?? .accentColor)
        .background(
            Capsule().fill(((tag.color?.color) ?? Color.accentColor).opacity(0.14))
        )
    }
}
