//
//  TagRepository.swift
//  NoteAI
//

import Foundation
import SwiftData
import os

@MainActor
protocol TagRepositoryProtocol: AnyObject {
    func allTags() throws -> [Tag]
    /// Return an existing tag with the normalized name or create a new one.
    func findOrCreate(name: String) -> Tag
    func delete(_ tag: Tag)
    func save() throws
}

@MainActor
final class TagRepository: TagRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func allTags() throws -> [Tag] {
        try context.fetch(
            FetchDescriptor<Tag>(sortBy: [SortDescriptor(\.name)])
        )
    }

    func findOrCreate(name: String) -> Tag {
        let normalized = Tag.normalize(name)
        var descriptor = FetchDescriptor<Tag>(predicate: #Predicate { $0.name == normalized })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let tag = Tag(name: normalized)
        context.insert(tag)
        trySave()
        return tag
    }

    func delete(_ tag: Tag) {
        context.delete(tag)
        trySave()
    }

    func save() throws {
        guard context.hasChanges else { return }
        try context.save()
    }

    private func trySave() {
        do {
            try save()
        } catch {
            AppLog.repository.error("Tag save failed: \(error, privacy: .public)")
        }
    }
}
