//
//  BlockType.swift
//  NoteAI
//
//  The kinds of blocks a note document is composed of. Stored as a stable raw
//  string on `NoteBlock`.
//

import SwiftUI

nonisolated enum BlockType: String, Codable, CaseIterable, Sendable, Identifiable {
    case paragraph
    case heading1
    case heading2
    case heading3
    case bulleted
    case numbered
    case todo
    case quote
    case callout
    case code
    case divider

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .paragraph: return "Text"
        case .heading1: return "Heading 1"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .bulleted: return "Bulleted List"
        case .numbered: return "Numbered List"
        case .todo: return "To-do"
        case .quote: return "Quote"
        case .callout: return "Callout"
        case .code: return "Code"
        case .divider: return "Divider"
        }
    }

    var systemImage: String {
        switch self {
        case .paragraph: return "text.alignleft"
        case .heading1: return "textformat.size.larger"
        case .heading2: return "textformat.size"
        case .heading3: return "textformat.size.smaller"
        case .bulleted: return "list.bullet"
        case .numbered: return "list.number"
        case .todo: return "checklist"
        case .quote: return "text.quote"
        case .callout: return "exclamationmark.bubble"
        case .code: return "curlybraces"
        case .divider: return "minus"
        }
    }

    /// Whether the block holds editable text.
    var isTextBearing: Bool { self != .divider }

    var isListItem: Bool { self == .bulleted || self == .numbered || self == .todo }

    var placeholder: String {
        switch self {
        case .paragraph: return "Type ‘/’ for commands"
        case .heading1: return "Heading 1"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .bulleted, .numbered: return "List item"
        case .todo: return "To-do"
        case .quote: return "Quote"
        case .callout: return "Callout"
        case .code: return "Code"
        case .divider: return ""
        }
    }

    var font: Font {
        switch self {
        case .heading1: return .system(.title, design: .default, weight: .bold)
        case .heading2: return .system(.title2, design: .default, weight: .bold)
        case .heading3: return .system(.title3, design: .default, weight: .semibold)
        case .code: return .system(.callout, design: .monospaced)
        case .quote: return .system(.body, design: .serif)
        default: return .body
        }
    }

    /// When the user presses return, the newly created block's type.
    var continuationType: BlockType {
        isListItem ? self : .paragraph
    }
}
