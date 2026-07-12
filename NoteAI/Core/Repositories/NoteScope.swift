//
//  NoteScope.swift
//  NoteAI
//
//  Describes *which* notes a list should show. Uses stable identifiers rather
//  than model references so it is Hashable/Sendable and safe to hold in view
//  state and navigation paths.
//

import Foundation

enum NoteScope: Hashable, Sendable {
    /// All active (non-archived, non-trashed) notes.
    case all
    /// Active notes marked favorite.
    case favorites
    /// Active notes, most-recently edited first.
    case recent
    /// Active notes in a specific folder.
    case folder(UUID)
    /// Active notes carrying a specific tag.
    case tag(UUID)
    /// Archived notes.
    case archived
    /// Trashed notes.
    case trash

    var title: String {
        switch self {
        case .all: return "All Notes"
        case .favorites: return "Favorites"
        case .recent: return "Recent"
        case .folder: return "Folder"
        case .tag: return "Tag"
        case .archived: return "Archive"
        case .trash: return "Trash"
        }
    }

    var systemImage: String {
        switch self {
        case .all: return "tray.full"
        case .favorites: return "star"
        case .recent: return "clock"
        case .folder: return "folder"
        case .tag: return "number"
        case .archived: return "archivebox"
        case .trash: return "trash"
        }
    }
}
