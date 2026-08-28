//
//  MeetingNotes.swift
//  NoteAI
//
//  Structured meeting-notes generation. The model returns JSON so the app can
//  build a consistent, Notion-style meeting-notes layout (summary, attendees,
//  discussion points, decisions, action items) rather than free-form markdown.
//

import Foundation

nonisolated struct MeetingNotes: Sendable {
    var title: String
    var date: String?
    var attendees: [String]
    var summary: String
    var keyPoints: [String]
    var decisions: [String]
    var actionItems: [ActionItem]

    struct ActionItem: Sendable {
        var task: String
        var owner: String?
    }
}

@MainActor
final class MeetingNotesGenerator {
    private let configuration: AIConfigurationService

    init(configuration: AIConfigurationService) {
        self.configuration = configuration
    }

    private static let systemPrompt = """
    You convert a meeting transcript into structured minutes. Respond with ONLY minified JSON \
    (no markdown, no code fences, no commentary) matching exactly this shape:
    {"title":string,"date":string|null,"attendees":[string],"summary":string,"keyPoints":[string],"decisions":[string],"actionItems":[{"task":string,"owner":string|null}]}
    Rules: infer a concise descriptive title; be faithful to the transcript and never invent facts; \
    leave arrays empty and fields null when the information is absent; keep the summary to 2-4 sentences.
    """

    func generate(from transcript: String) async throws -> MeetingNotes {
        let (provider, model) = try configuration.resolvePreferred(role: .writing)
        let raw = try await provider.complete(
            messages: [.system(Self.systemPrompt), .user(transcript)],
            model: model
        )
        return try Self.parse(raw)
    }

    /// Parse the model's response, tolerating stray text around the JSON object.
    static func parse(_ raw: String) throws -> MeetingNotes {
        guard let start = raw.firstIndex(of: "{"), let end = raw.lastIndex(of: "}") else {
            throw AIError.decoding("The model did not return JSON meeting notes.")
        }
        let json = String(raw[start...end])
        guard let data = json.data(using: .utf8) else {
            throw AIError.decoding("Meeting notes JSON was not valid UTF-8.")
        }
        do {
            let dto = try JSONDecoder().decode(MeetingNotesDTO.self, from: data)
            return dto.model
        } catch {
            throw AIError.decoding(String(describing: error))
        }
    }

    private struct MeetingNotesDTO: Decodable {
        var title: String?
        var date: String?
        var attendees: [String]?
        var summary: String?
        var keyPoints: [String]?
        var decisions: [String]?
        var actionItems: [ActionItemDTO]?

        struct ActionItemDTO: Decodable {
            var task: String
            var owner: String?
        }

        var model: MeetingNotes {
            MeetingNotes(
                title: title?.isEmpty == false ? title! : "Meeting Notes",
                date: date,
                attendees: attendees ?? [],
                summary: summary ?? "",
                keyPoints: keyPoints ?? [],
                decisions: decisions ?? [],
                actionItems: (actionItems ?? []).map { .init(task: $0.task, owner: $0.owner) }
            )
        }
    }
}
