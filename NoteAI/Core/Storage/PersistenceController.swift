//
//  PersistenceController.swift
//  NoteAI
//
//  Owns the SwiftData `ModelContainer`. This is the single source of truth for
//  the on-device store. Sync backends (iCloud, etc.) are intentionally not wired
//  here in v1; the schema is designed so they can be layered on later.
//

import Foundation
import SwiftData
import os

/// Centralized SwiftData stack. Provides the production container plus an
/// in-memory container used for previews and tests.
enum PersistenceController {

    /// The complete list of persisted model types. Add new `@Model` types here
    /// whenever the schema grows so migrations and the container stay in sync.
    static let models: [any PersistentModel.Type] = [
        Note.self,
        Folder.self,
        Tag.self,
        Attachment.self,
        NoteBlock.self,
        AIProviderConfig.self,
        ModelAssignment.self,
        ChatSession.self,
        ChatMessage.self,
        NoteChunk.self
    ]

    static let schema = Schema(models)

    /// The app's shared, on-disk container.
    static func makeSharedContainer() -> ModelContainer {
        let configuration = ModelConfiguration(
            "NoteAI",
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // A failure here means the store is unreadable/unmigratable. Rather than
            // crashing a shipping app blind, fall back to a fresh in-memory store so
            // the UI still launches; the failure is surfaced via logging.
            AppLog.persistence.error("Failed to load on-disk store: \(error, privacy: .public). Falling back to in-memory store.")
            return makeInMemoryContainer()
        }
    }

    /// An ephemeral container that never touches disk. Used for SwiftUI previews
    /// and unit tests.
    static func makeInMemoryContainer() -> ModelContainer {
        let configuration = ModelConfiguration(
            "NoteAI-Memory",
            schema: schema,
            isStoredInMemoryOnly: true,
            allowsSave: true
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Unable to create in-memory ModelContainer: \(error)")
        }
    }
}

// MARK: - Preview support

@MainActor
enum PreviewData {
    /// A container pre-populated with representative sample content for previews.
    static let container: ModelContainer = {
        let container = PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        seed(into: context)
        try? context.save()
        return container
    }()

    static func seed(into context: ModelContext) {
        let work = Folder(name: "Work", iconName: "briefcase", color: .blue, sortIndex: 0)
        let personal = Folder(name: "Personal", iconName: "house", color: .green, sortIndex: 1)
        context.insert(work)
        context.insert(personal)

        let ideaTag = Tag(name: "ideas", color: .purple)
        let urgentTag = Tag(name: "urgent", color: .red)
        context.insert(ideaTag)
        context.insert(urgentTag)

        let samples: [(String, String, Folder?, [Tag], Bool, Bool)] = [
            ("Product Roadmap Q3",
             "Ship the block editor, then RAG search.\nFollow up with the AI provider matrix.",
             work, [urgentTag], true, true),
            ("Meeting Notes — Design Sync",
             "Decisions:\n- Adopt Liquid Glass surfaces\n- Sidebar-first navigation",
             work, [], false, false),
            ("Reading List",
             "Books to read this summer and a few essays worth revisiting.",
             personal, [ideaTag], true, false),
            ("Grocery Run",
             "Milk, eggs, coffee, olive oil, a lemon or two.",
             personal, [], false, false)
        ]

        for (index, sample) in samples.enumerated() {
            let note = Note(
                title: sample.0,
                content: sample.1,
                createdAt: .now.addingTimeInterval(TimeInterval(-index * 3600)),
                updatedAt: .now.addingTimeInterval(TimeInterval(-index * 1800)),
                isFavorite: sample.4,
                isPinned: sample.5,
                folder: sample.2,
                tags: sample.3
            )
            context.insert(note)
        }
    }
}
