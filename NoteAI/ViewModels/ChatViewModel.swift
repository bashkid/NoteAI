//
//  ChatViewModel.swift
//  NoteAI
//
//  Drives a chat session: builds the user-selected note context, streams the
//  assistant reply, and persists messages. Context retrieval is deliberately
//  simple here (full note text, capped); Phase 8 (RAG) swaps in semantic
//  retrieval behind the same seam.
//

import Foundation
import Observation

@MainActor
@Observable
final class ChatViewModel {
    let session: ChatSession

    var input = ""
    private(set) var isStreaming = false
    private(set) var errorMessage: String?

    private let chatRepository: any ChatRepositoryProtocol
    private let noteRepository: any NoteRepositoryProtocol
    private let configuration: AIConfigurationService
    private let semanticIndex: SemanticIndexService
    private var streamTask: Task<Void, Never>?

    /// Max characters of note context sent to the model.
    private let contextCharacterBudget = 12_000

    init(
        session: ChatSession,
        chatRepository: any ChatRepositoryProtocol,
        noteRepository: any NoteRepositoryProtocol,
        configuration: AIConfigurationService,
        semanticIndex: SemanticIndexService
    ) {
        self.session = session
        self.chatRepository = chatRepository
        self.noteRepository = noteRepository
        self.configuration = configuration
        self.semanticIndex = semanticIndex
    }

    var messages: [ChatMessage] { session.orderedMessages }

    var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isStreaming
    }

    var contextSummary: String {
        if session.useEntireLibrary { return "Entire library" }
        let count = session.contextNoteIDs.count
        switch count {
        case 0: return "No context"
        case 1: return "1 note"
        default: return "\(count) notes"
        }
    }

    // MARK: Send

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        input = ""
        errorMessage = nil

        chatRepository.addMessage(role: .user, content: text, to: session)
        if session.title == "New Chat" {
            session.title = String(text.prefix(40))
        }
        let assistant = chatRepository.addMessage(role: .assistant, content: "", to: session)

        isStreaming = true
        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (provider, model) = try configuration.resolvePreferred(role: .reasoning)
                let prompt = buildPrompt(query: text, excluding: assistant)
                for try await event in provider.streamChat(messages: prompt, model: model, options: .default) {
                    if Task.isCancelled { break }
                    if let delta = event.textDelta { assistant.content += delta }
                }
                chatRepository.touch(session)
            } catch is CancellationError {
                // Leave whatever streamed so far.
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                if assistant.content.isEmpty {
                    assistant.content = "⚠️ \(message)"
                }
                errorMessage = message
            }
            isStreaming = false
            chatRepository.save()
        }
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
        isStreaming = false
    }

    // MARK: Prompt building

    private func buildPrompt(query: String, excluding assistantPlaceholder: ChatMessage) -> [AIMessage] {
        var prompt: [AIMessage] = [.system(systemPrompt(query: query))]
        for message in session.orderedMessages where message.id != assistantPlaceholder.id {
            prompt.append(AIMessage(role: message.role, content: message.content))
        }
        return prompt
    }

    private func systemPrompt(query: String) -> String {
        let context = buildContextText(query: query)
        if context.isEmpty {
            return "You are Aether, a helpful assistant embedded in a private note-taking app. Answer clearly and concisely."
        }
        return """
        You are Aether, a helpful assistant embedded in a private note-taking app. \
        Answer the user's questions using the note context below when relevant. If the answer \
        is not contained in the context, say so and answer from general knowledge.

        --- BEGIN NOTES CONTEXT ---
        \(context)
        --- END NOTES CONTEXT ---
        """
    }

    private func buildContextText(query: String) -> String {
        let notes = contextNotes()
        guard !notes.isEmpty else { return "" }

        // Preferred path: on-device semantic retrieval (RAG).
        if semanticIndex.isAvailable {
            semanticIndex.ensureIndexed(notes)
            let scope = session.useEntireLibrary ? nil : session.contextNoteIDs
            let matches = semanticIndex.search(query: query, in: scope, limit: 8)
            if !matches.isEmpty {
                let titlesByID = Dictionary(uniqueKeysWithValues: notes.map { ($0.id, $0.displayTitle) })
                var text = ""
                for match in matches {
                    let title = titlesByID[match.noteID] ?? "Note"
                    text += "### \(title)\n\(match.text)\n\n"
                    if text.count >= contextCharacterBudget { break }
                }
                return String(text.prefix(contextCharacterBudget))
            }
        }

        // Fallback: include full note text (capped).
        var text = ""
        for note in notes {
            text += "## \(note.displayTitle)\n\(note.content)\n\n"
            if text.count >= contextCharacterBudget { break }
        }
        return String(text.prefix(contextCharacterBudget))
    }

    private func contextNotes() -> [Note] {
        if session.useEntireLibrary {
            return (try? noteRepository.notes(in: .all, searchText: "", sort: .updatedDescending)) ?? []
        }
        return session.contextNoteIDs.compactMap { id in
            try? noteRepository.note(with: id)
        }
    }

    // MARK: Context selection

    func setContext(noteIDs: [UUID], useLibrary: Bool) {
        session.useEntireLibrary = useLibrary
        session.contextNoteIDs = useLibrary ? [] : noteIDs
        chatRepository.touch(session)
    }
}
