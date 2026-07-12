//
//  SharedEnums.swift
//  NoteAI
//
//  Shared value types used across the domain and persistence layers.
//

import Foundation
import SwiftUI

/// The lifecycle state of a note. A note is always in exactly one primary state.
/// Favorite / pinned / locked are orthogonal flags stored separately on the model.
enum NoteStatus: String, Codable, CaseIterable, Sendable {
    case active
    case archived
    case trashed
}

/// The kind of binary attachment associated with a note.
enum AttachmentKind: String, Codable, CaseIterable, Sendable {
    case image
    case audio
    case pdf
    case video
    case file

    var systemImage: String {
        switch self {
        case .image: return "photo"
        case .audio: return "waveform"
        case .pdf: return "doc.richtext"
        case .video: return "video"
        case .file: return "paperclip"
        }
    }
}

/// A small, curated palette used to tag folders, tags and notes with color.
/// Stored as a stable raw string so it survives schema migrations.
enum PaletteColor: String, Codable, CaseIterable, Sendable, Identifiable {
    case graphite
    case red
    case orange
    case yellow
    case green
    case teal
    case blue
    case indigo
    case purple
    case pink

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .graphite: return Color(.systemGray)
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .teal: return .teal
        case .blue: return .blue
        case .indigo: return .indigo
        case .purple: return .purple
        case .pink: return .pink
        }
    }

    var displayName: String {
        rawValue.capitalized
    }
}

/// Sort options for the notes list.
enum NoteSortOrder: String, Codable, CaseIterable, Sendable, Identifiable {
    case updatedDescending
    case updatedAscending
    case createdDescending
    case createdAscending
    case titleAscending
    case titleDescending

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .updatedDescending: return "Last Edited (Newest)"
        case .updatedAscending: return "Last Edited (Oldest)"
        case .createdDescending: return "Date Created (Newest)"
        case .createdAscending: return "Date Created (Oldest)"
        case .titleAscending: return "Title (A–Z)"
        case .titleDescending: return "Title (Z–A)"
        }
    }
}
