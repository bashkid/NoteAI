//
//  BlockRepository.swift
//  NoteAI
//
//  Persistence for a note's block document: ordering, insertion, deletion,
//  reordering, and keeping the note's plain-text `content` projection in sync.
//

import Foundation
import SwiftData
import SwiftUI
import os

@MainActor
protocol BlockRepositoryProtocol: AnyObject {
    /// Blocks for a note, sorted by order. Seeds an initial document from the
    /// note's legacy `content` when the note has none yet.
    func blocks(for note: Note) -> [NoteBlock]

    @discardableResult
    func insertBlock(_ type: BlockType, after block: NoteBlock?, in note: Note, text: String) -> NoteBlock

    func delete(_ block: NoteBlock, in note: Note)
    func move(in note: Note, fromOffsets: IndexSet, toOffset: Int)

    /// Recompute the note's plain-text content from its blocks and persist.
    func syncContent(of note: Note)
    func save()
}

@MainActor
final class BlockRepository: BlockRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func blocks(for note: Note) -> [NoteBlock] {
        if note.blocks.isEmpty {
            seed(note)
        }
        return note.blocks.sorted { $0.order < $1.order }
    }

    /// Build an initial block document from the note's existing plain text.
    private func seed(_ note: Note) {
        let lines = note.content
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }

        let meaningful = lines.filter { !$0.isEmpty }
        if meaningful.isEmpty {
            let block = NoteBlock(type: .paragraph, text: "", order: 0, note: note)
            context.insert(block)
        } else {
            for (index, line) in meaningful.enumerated() {
                let block = NoteBlock(type: .paragraph, text: line, order: index, note: note)
                context.insert(block)
            }
        }
        save()
    }

    @discardableResult
    func insertBlock(_ type: BlockType, after block: NoteBlock?, in note: Note, text: String = "") -> NoteBlock {
        let ordered = note.blocks.sorted { $0.order < $1.order }
        let insertIndex: Int
        if let block, let idx = ordered.firstIndex(where: { $0.id == block.id }) {
            insertIndex = idx + 1
        } else {
            insertIndex = ordered.count
        }
        let newBlock = NoteBlock(type: type, text: text, order: insertIndex, note: note)
        context.insert(newBlock)

        // Shift subsequent blocks down.
        for existing in ordered where existing.order >= insertIndex {
            existing.order += 1
        }
        renumber(note)
        syncContent(of: note)
        return newBlock
    }

    func delete(_ block: NoteBlock, in note: Note) {
        context.delete(block)
        renumber(note)
        // Never leave a note with zero blocks.
        if note.blocks.isEmpty || note.blocks.allSatisfy({ $0.id == block.id }) {
            let paragraph = NoteBlock(type: .paragraph, text: "", order: 0, note: note)
            context.insert(paragraph)
        }
        syncContent(of: note)
    }

    func move(in note: Note, fromOffsets: IndexSet, toOffset: Int) {
        var ordered = note.blocks.sorted { $0.order < $1.order }
        ordered.move(fromOffsets: fromOffsets, toOffset: toOffset)
        for (index, block) in ordered.enumerated() { block.order = index }
        syncContent(of: note)
    }

    func syncContent(of note: Note) {
        let ordered = note.blocks.sorted { $0.order < $1.order }
        note.content = ordered
            .filter { $0.type != .divider }
            .map(\.text)
            .joined(separator: "\n")
        note.updatedAt = .now
        save()
    }

    private func renumber(_ note: Note) {
        let ordered = note.blocks.sorted { $0.order < $1.order }
        for (index, block) in ordered.enumerated() { block.order = index }
    }

    func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            AppLog.repository.error("Block save failed: \(error, privacy: .public)")
        }
    }
}
