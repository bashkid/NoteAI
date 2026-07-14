//
//  BlockType.swift
//  NoteAI
//
//  The kinds of blocks a note document is composed of. Stored as a stable raw
//  string on `NoteBlock`. Grouped into categories for the insert menu.
//

import SwiftUI

nonisolated enum BlockType: String, Codable, CaseIterable, Sendable, Identifiable {
    // Basic
    case paragraph
    case heading1
    case heading2
    case heading3
    case heading4
    case bulleted
    case numbered
    case todo
    case toggle
    case quote
    case callout
    case divider
    case linkToPage
    case page

    // Media
    case image
    case video
    case audio
    case code
    case file
    case bookmark

    // Advanced
    case tableOfContents
    case equation
    case breadcrumb
    case toggleHeading
    case mermaid

    var id: String { rawValue }

    enum Category: String, CaseIterable, Identifiable, Sendable {
        case basic = "Basic Blocks"
        case media = "Media"
        case advanced = "Advanced Blocks"
        var id: String { rawValue }
    }

    var category: Category {
        switch self {
        case .paragraph, .heading1, .heading2, .heading3, .heading4, .bulleted, .numbered,
             .todo, .toggle, .quote, .callout, .divider, .linkToPage, .page:
            return .basic
        case .image, .video, .audio, .code, .file, .bookmark:
            return .media
        case .tableOfContents, .equation, .breadcrumb, .toggleHeading, .mermaid:
            return .advanced
        }
    }

    var displayName: String {
        switch self {
        case .paragraph: return "Text"
        case .heading1: return "Heading 1"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .heading4: return "Heading 4"
        case .bulleted: return "Bulleted List"
        case .numbered: return "Numbered List"
        case .todo: return "To-do"
        case .toggle: return "Toggle List"
        case .quote: return "Quote"
        case .callout: return "Callout"
        case .divider: return "Divider"
        case .linkToPage: return "Link to Page"
        case .page: return "Page"
        case .image: return "Image"
        case .video: return "Video"
        case .audio: return "Audio"
        case .code: return "Code"
        case .file: return "File"
        case .bookmark: return "Web Bookmark"
        case .tableOfContents: return "Table of Contents"
        case .equation: return "Block Equation"
        case .breadcrumb: return "Breadcrumb"
        case .toggleHeading: return "Toggle Heading"
        case .mermaid: return "Mermaid Diagram"
        }
    }

    var systemImage: String {
        switch self {
        case .paragraph: return "text.alignleft"
        case .heading1: return "textformat.size.larger"
        case .heading2: return "textformat.size"
        case .heading3: return "textformat.size.smaller"
        case .heading4: return "textformat"
        case .bulleted: return "list.bullet"
        case .numbered: return "list.number"
        case .todo: return "checklist"
        case .toggle: return "chevron.right.circle"
        case .quote: return "text.quote"
        case .callout: return "exclamationmark.bubble"
        case .divider: return "minus"
        case .linkToPage: return "link"
        case .page: return "doc.text"
        case .image: return "photo"
        case .video: return "video"
        case .audio: return "waveform"
        case .code: return "curlybraces"
        case .file: return "paperclip"
        case .bookmark: return "globe"
        case .tableOfContents: return "list.bullet.indent"
        case .equation: return "function"
        case .breadcrumb: return "arrow.turn.left.up"
        case .toggleHeading: return "chevron.right.square"
        case .mermaid: return "flowchart"
        }
    }

    /// Blocks whose primary content is user-typed text.
    var isTextBearing: Bool {
        switch self {
        case .divider, .image, .video, .audio, .file, .bookmark,
             .tableOfContents, .breadcrumb, .linkToPage, .page:
            return false
        default:
            return true
        }
    }

    var isListItem: Bool { self == .bulleted || self == .numbered || self == .todo }

    var isMedia: Bool {
        switch self {
        case .image, .video, .audio, .file: return true
        default: return false
        }
    }

    var placeholder: String {
        switch self {
        case .paragraph: return "Type ‘/’ for commands"
        case .heading1, .toggleHeading: return "Heading"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .heading4: return "Heading 4"
        case .bulleted, .numbered: return "List item"
        case .todo: return "To-do"
        case .toggle: return "Toggle"
        case .quote: return "Quote"
        case .callout: return "Callout"
        case .code: return "Code"
        case .equation: return "LaTeX, e.g. E = mc^2"
        case .mermaid: return "graph TD; A-->B;"
        default: return ""
        }
    }

    var font: Font {
        switch self {
        case .heading1: return .system(.title, design: .default, weight: .bold)
        case .heading2: return .system(.title2, design: .default, weight: .bold)
        case .heading3: return .system(.title3, design: .default, weight: .semibold)
        case .heading4, .toggleHeading: return .system(.headline)
        case .code, .mermaid, .equation: return .system(.callout, design: .monospaced)
        case .quote: return .system(.body, design: .serif)
        default: return .body
        }
    }

    var continuationType: BlockType {
        isListItem ? self : .paragraph
    }
}
