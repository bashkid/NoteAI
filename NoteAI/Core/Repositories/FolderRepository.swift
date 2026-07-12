//
//  FolderRepository.swift
//  NoteAI
//

import Foundation
import SwiftData
import os

@MainActor
protocol FolderRepositoryProtocol: AnyObject {
    /// Top-level folders (no parent), ordered for display.
    func rootFolders() throws -> [Folder]
    func allFolders() throws -> [Folder]
    @discardableResult
    func createFolder(name: String, parent: Folder?) -> Folder
    func rename(_ folder: Folder, to name: String)
    func delete(_ folder: Folder)
    func save() throws
}

@MainActor
final class FolderRepository: FolderRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func rootFolders() throws -> [Folder] {
        let descriptor = FetchDescriptor<Folder>(
            predicate: #Predicate { $0.parent == nil },
            sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor)
    }

    func allFolders() throws -> [Folder] {
        try context.fetch(
            FetchDescriptor<Folder>(sortBy: [SortDescriptor(\.name)])
        )
    }

    @discardableResult
    func createFolder(name: String, parent: Folder?) -> Folder {
        let siblingCount = (try? rootFolders().count) ?? 0
        let folder = Folder(name: name, sortIndex: siblingCount, parent: parent)
        context.insert(folder)
        trySave()
        return folder
    }

    func rename(_ folder: Folder, to name: String) {
        folder.name = name
        folder.updatedAt = .now
        trySave()
    }

    func delete(_ folder: Folder) {
        // Detach notes so they survive as loose (unfiled) notes rather than being
        // cascade-deleted along with the folder.
        for note in folder.notes {
            note.folder = nil
        }
        context.delete(folder)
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
            AppLog.repository.error("Folder save failed: \(error, privacy: .public)")
        }
    }
}
