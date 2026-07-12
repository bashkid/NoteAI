//
//  VoiceNoteViewModel.swift
//  NoteAI
//
//  Orchestrates the voice-note flow: record audio, transcribe it on-device, and
//  optionally summarize the transcript with the user's configured AI model,
//  finally persisting a note with the audio attached.
//

import Foundation
import Observation

@MainActor
@Observable
final class VoiceNoteViewModel {
    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
        case ready
        case summarizing
    }

    private(set) var phase: Phase = .idle
    private(set) var transcript = ""
    private(set) var summary: String?
    private(set) var errorMessage: String?

    let recorder = AudioRecorder()

    private let noteRepository: any NoteRepositoryProtocol
    private let aiConfiguration: AIConfigurationService
    private let transcription: any TranscriptionServiceProtocol
    private var audioURL: URL?

    init(
        noteRepository: any NoteRepositoryProtocol,
        aiConfiguration: AIConfigurationService,
        transcription: any TranscriptionServiceProtocol = SpeechTranscriptionService()
    ) {
        self.noteRepository = noteRepository
        self.aiConfiguration = aiConfiguration
        self.transcription = transcription
    }

    var isBusy: Bool { phase == .transcribing || phase == .summarizing }
    var canSummarize: Bool { phase == .ready && !transcript.isEmpty }
    var hasRecording: Bool { audioURL != nil }

    // MARK: Recording

    func startRecording() async {
        errorMessage = nil
        guard await recorder.requestPermission() else {
            errorMessage = AudioRecorder.RecorderError.permissionDenied.errorDescription
            return
        }
        do {
            try recorder.start()
            phase = .recording
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopAndTranscribe() async {
        guard phase == .recording else { return }
        audioURL = recorder.stop()
        guard let url = audioURL else {
            phase = .idle
            return
        }
        phase = .transcribing
        do {
            transcript = try await transcription.transcribe(fileURL: url, locale: .current)
            if transcript.isEmpty {
                errorMessage = "No speech was detected in the recording."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        // Land in `.ready` regardless, so the user can still save the audio.
        phase = .ready
    }

    func discard() {
        recorder.cancel()
        audioURL = nil
        transcript = ""
        summary = nil
        errorMessage = nil
        phase = .idle
    }

    // MARK: Summarize

    func summarize() async {
        guard !transcript.isEmpty else { return }
        phase = .summarizing
        errorMessage = nil
        do {
            let (provider, model) = try resolveSummarizer()
            let messages: [AIMessage] = [
                .system("You summarize voice-note transcripts into a few concise bullet points, capturing the key ideas and any action items."),
                .user(transcript)
            ]
            let result = try await provider.complete(messages: messages, model: model)
            summary = result.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            errorMessage = error.localizedDescription
        }
        phase = .ready
    }

    /// Pick the first configured model across sensible roles for summarization.
    private func resolveSummarizer() throws -> (any AIProvider, String) {
        for role in [ModelRole.fast, .cheap, .writing, .reasoning] {
            if let resolved = try? aiConfiguration.resolve(role: role) {
                return resolved
            }
        }
        throw AIError.notSupported("No AI model is configured. Add a provider and assign a model in Settings to summarize.")
    }

    // MARK: Save

    @discardableResult
    func save(in folder: Folder?) -> Note {
        let note = noteRepository.createNote(in: folder)
        note.title = suggestedTitle
        note.iconName = "waveform"
        note.content = composedContent

        if let url = audioURL, let data = try? Data(contentsOf: url) {
            let attachment = Attachment(
                filename: url.lastPathComponent,
                kind: .audio,
                data: data,
                extractedText: transcript.isEmpty ? nil : transcript,
                note: note
            )
            noteRepository.addAttachment(attachment, to: note)
        }
        try? noteRepository.save()
        return note
    }

    private var suggestedTitle: String {
        let firstLine = transcript
            .split(separator: "\n")
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespaces)
        if let firstLine, !firstLine.isEmpty {
            return String(firstLine.prefix(60))
        }
        return "Voice Note"
    }

    private var composedContent: String {
        var parts: [String] = []
        if let summary, !summary.isEmpty {
            parts.append("Summary\n\(summary)")
            if !transcript.isEmpty { parts.append("Transcript\n\(transcript)") }
        } else {
            parts.append(transcript)
        }
        return parts.joined(separator: "\n\n")
    }
}
