//
//  NoteRowView.swift
//  NoteAI
//
//  A single row in the notes list: title, preview, timestamp and status glyphs.
//

import SwiftUI

struct NoteRowView: View {
    let note: Note

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            accent

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(spacing: DS.Spacing.xs) {
                    Text(note.displayTitle)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer(minLength: DS.Spacing.xs)
                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                    if note.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }

                Text(note.contentPreview)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: DS.Spacing.sm) {
                    Text(note.updatedAt.listTimestamp)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !note.tags.isEmpty {
                        Text(note.tags.prefix(3).map(\.displayName).joined(separator: " "))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.vertical, DS.Spacing.xxs)
    }

    @ViewBuilder
    private var accent: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill((note.color?.color) ?? Color.clear)
            .frame(width: 3)
            .frame(maxHeight: .infinity)
            .opacity(note.color == nil ? 0 : 1)
    }
}
