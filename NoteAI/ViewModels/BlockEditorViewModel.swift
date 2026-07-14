//
//  BlockEditorViewModel.swift
//  NoteAI
//
//  Drives the block document for a note: loading, insertion, deletion,
//  reordering, type conversion, return/checkbox handling and debounced content
//  sync. The note's plain `content` stays in sync for search / AI / export.
//

import Foundation
import Observation

@MainActor
@Observable
final class BlockEditorViewModel {
    let note: Note

    private(set) var blocks: [NoteBlock] = []
    /// Block that should receive keyboard focus (e.g. a newly created one).
    var focusedBlockID: UUID?
    /// Block currently showing the slash "insert block" picker.
    var slashTargetID: UUID?

    private let repository: any BlockRepositoryProtocol
    private let noteRepository: any NoteRepositoryProtocol
    private var syncTask: Task<Void, Never>?

    init(note: Note, repository: any BlockRepositoryProtocol, noteRepository: any NoteRepositoryProtocol) {
        self.note = note
        self.repository = repository
        self.noteRepository = noteRepository
        reload()
    }

    private func reload() {
        blocks = repository.blocks(for: note)
    }

    // MARK: Text editing

    func textDidChange(in block: NoteBlock) {
        // A newline means the user pressed return — split into a new block.
        if block.text.contains("\n") {
            handleNewline(in: block)
            return
        }
        // Typing a lone "/" opens the insert-block picker.
        if block.text == "/" {
            slashTargetID = block.id
        }
        scheduleSync()
    }

    private func handleNewline(in block: NoteBlock) {
        guard let range = block.text.firstRange(of: "\n") else { return }
        let before = String(block.text[..<range.lowerBound])
        let after = String(block.text[range.upperBound...])

        // Pressing return on an empty list/quote item ends the list instead.
        if before.isEmpty && after.isEmpty && block.type != .paragraph {
            convert(block, to: .paragraph)
            return
        }

        block.text = before
        let newBlock = repository.insertBlock(block.type.continuationType, after: block, in: note, text: after)
        reload()
        focusedBlockID = newBlock.id
    }

    // MARK: Structural operations

    func insertBlock(_ type: BlockType, after block: NoteBlock?) {
        let new = repository.insertBlock(type, after: block, in: note, text: "")
        reload()
        if type.isTextBearing { focusedBlockID = new.id }
    }

    func appendParagraphAndFocus() {
        let new = repository.insertBlock(.paragraph, after: blocks.last, in: note, text: "")
        reload()
        focusedBlockID = new.id
    }

    func delete(_ block: NoteBlock) {
        let ordered = blocks
        let priorID = ordered.firstIndex(where: { $0.id == block.id }).flatMap { $0 > 0 ? ordered[$0 - 1].id : nil }
        repository.delete(block, in: note)
        reload()
        focusedBlockID = priorID ?? blocks.first?.id
    }

    func convert(_ block: NoteBlock, to type: BlockType) {
        block.type = type
        if type != .todo { block.isChecked = false }
        reload()
        scheduleSync()
    }

    func toggleCheck(_ block: NoteBlock) {
        block.isChecked.toggle()
        scheduleSync()
    }

    func move(fromOffsets: IndexSet, toOffset: Int) {
        repository.move(in: note, fromOffsets: fromOffsets, toOffset: toOffset)
        reload()
    }

    func moveUp(_ block: NoteBlock) {
        guard let index = blocks.firstIndex(where: { $0.id == block.id }), index > 0 else { return }
        move(fromOffsets: IndexSet(integer: index), toOffset: index - 1)
    }

    func moveDown(_ block: NoteBlock) {
        guard let index = blocks.firstIndex(where: { $0.id == block.id }), index < blocks.count - 1 else { return }
        move(fromOffsets: IndexSet(integer: index), toOffset: index + 2)
    }

    // MARK: Slash menu

    func applySlash(_ type: BlockType, to blockID: UUID) {
        guard let block = blocks.first(where: { $0.id == blockID }) else { return }
        block.text = ""
        block.type = type
        slashTargetID = nil
        reload()
        if type.isTextBearing { focusedBlockID = block.id }
        scheduleSync()
    }

    func cancelSlash() {
        if let id = slashTargetID, let block = blocks.first(where: { $0.id == id }), block.text == "/" {
            block.text = ""
        }
        slashTargetID = nil
    }

    // MARK: AI result application

    func replaceAllText(with text: String) {
        for block in note.blocks { repository.delete(block, in: note) }
        // `delete` guarantees at least one empty paragraph remains; reuse it.
        reload()
        appendParagraphs(from: text, replacingLeadingEmpty: true)
    }

    func appendParagraphs(from text: String, replacingLeadingEmpty: Bool = false) {
        let paragraphs = text
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var anchor = blocks.last
        if replacingLeadingEmpty, let first = blocks.first, blocks.count == 1, first.text.isEmpty, let text = paragraphs.first {
            first.text = text
            anchor = first
            for paragraph in paragraphs.dropFirst() {
                anchor = repository.insertBlock(.paragraph, after: anchor, in: note, text: paragraph)
            }
        } else {
            for paragraph in paragraphs {
                anchor = repository.insertBlock(.paragraph, after: anchor, in: note, text: paragraph)
            }
        }
        reload()
        repository.syncContent(of: note)
    }

    // MARK: Media & links

    /// Attach binary media to a block, creating an `Attachment` on the note.
    func attachMedia(data: Data, filename: String, kind: AttachmentKind, to block: NoteBlock) {
        let attachment = Attachment(filename: filename, kind: kind, data: data)
        block.attachmentID = attachment.id
        noteRepository.addAttachment(attachment, to: note)
        reload()
    }

    func attachment(for block: NoteBlock) -> Attachment? {
        guard let id = block.attachmentID else { return nil }
        return note.attachments.first { $0.id == id }
    }

    func setURL(_ url: String, on block: NoteBlock) {
        block.urlString = url.trimmingCharacters(in: .whitespacesAndNewlines)
        flush()
    }

    /// Create a nested sub-page linked from a `.page` block.
    @discardableResult
    func createLinkedPage(for block: NoteBlock, title: String = "Untitled") -> Note {
        let child = noteRepository.createSubpage(of: note)
        child.title = title
        block.urlString = child.id.uuidString
        flush()
        return child
    }

    /// Link an existing note from a `.linkToPage` block.
    func linkExistingNote(_ target: Note, on block: NoteBlock) {
        block.urlString = target.id.uuidString
        flush()
    }

    func linkedNote(for block: NoteBlock) -> Note? {
        guard let raw = block.urlString, let id = UUID(uuidString: raw) else { return nil }
        return try? noteRepository.note(with: id)
    }

    /// Heading blocks in document order, for the table of contents.
    var headings: [NoteBlock] {
        blocks.filter {
            $0.type == .heading1 || $0.type == .heading2 || $0.type == .heading3 ||
            $0.type == .heading4 || $0.type == .toggleHeading
        }
    }

    // MARK: Display helpers

    /// The 1-based number to show for a numbered-list block, counting the
    /// contiguous run of numbered items it belongs to.
    func displayNumber(for block: NoteBlock) -> Int {
        guard block.type == .numbered else { return 0 }
        var count = 0
        for candidate in blocks {
            if candidate.type == .numbered {
                count += 1
                if candidate.id == block.id { return count }
            } else {
                if candidate.id == block.id { break }
                count = 0
            }
        }
        return count
    }

    // MARK: Persistence

    private func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, !Task.isCancelled else { return }
            self.repository.syncContent(of: self.note)
        }
    }

    func flush() {
        syncTask?.cancel()
        repository.syncContent(of: note)
    }
}
