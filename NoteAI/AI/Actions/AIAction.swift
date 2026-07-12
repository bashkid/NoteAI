//
//  AIAction.swift
//  NoteAI
//
//  The catalog of one-tap AI actions that operate on note text. Each action
//  knows how to build its prompt, which model role it prefers, and how its
//  result should be applied back to the note.
//

import Foundation

nonisolated enum AIAction: String, CaseIterable, Identifiable, Sendable {
    // Meeting / summarization
    case summarize
    case minutesOfMeeting
    case keyPoints
    case actionItems
    // Writing transforms
    case improve
    case fixGrammar
    case professionalTone
    case concise
    case expand
    case rewrite
    case continueWriting
    // Understanding / generation
    case explain
    case generateTitle
    case translate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .summarize: return "Summarize"
        case .minutesOfMeeting: return "Minutes of Meeting"
        case .keyPoints: return "Key Points"
        case .actionItems: return "Extract Action Items"
        case .improve: return "Improve Writing"
        case .fixGrammar: return "Fix Spelling & Grammar"
        case .professionalTone: return "Make Professional"
        case .concise: return "Make Concise"
        case .expand: return "Expand"
        case .rewrite: return "Rewrite"
        case .continueWriting: return "Continue Writing"
        case .explain: return "Explain"
        case .generateTitle: return "Generate Title"
        case .translate: return "Translate…"
        }
    }

    var systemImage: String {
        switch self {
        case .summarize: return "text.line.first.and.arrowtriangle.forward"
        case .minutesOfMeeting: return "person.2.badge.gearshape"
        case .keyPoints: return "list.bullet.rectangle"
        case .actionItems: return "checklist"
        case .improve: return "wand.and.stars"
        case .fixGrammar: return "checkmark.seal"
        case .professionalTone: return "briefcase"
        case .concise: return "arrow.down.right.and.arrow.up.left"
        case .expand: return "arrow.up.left.and.arrow.down.right"
        case .rewrite: return "arrow.triangle.2.circlepath"
        case .continueWriting: return "text.append"
        case .explain: return "lightbulb"
        case .generateTitle: return "textformat"
        case .translate: return "character.bubble"
        }
    }

    /// Preferred model role for routing.
    var role: ModelRole {
        switch self {
        case .summarize, .keyPoints, .actionItems, .fixGrammar, .generateTitle: return .fast
        case .minutesOfMeeting, .improve, .professionalTone, .concise, .expand, .rewrite, .continueWriting: return .writing
        case .explain: return .reasoning
        case .translate: return .translation
        }
    }

    var requiresLanguage: Bool { self == .translate }

    /// How the produced text should be applied to the note by default.
    enum ApplyMode { case replace, append, title }

    var defaultApply: ApplyMode {
        switch self {
        case .summarize, .minutesOfMeeting, .keyPoints, .actionItems, .continueWriting, .explain:
            return .append
        case .improve, .fixGrammar, .professionalTone, .concise, .expand, .rewrite, .translate:
            return .replace
        case .generateTitle:
            return .title
        }
    }

    /// The prompt sent to the model.
    func messages(input: String, language: String?) -> [AIMessage] {
        [.system(systemPrompt(language: language)), .user(input)]
    }

    private func systemPrompt(language: String?) -> String {
        switch self {
        case .summarize:
            return "Summarize the following note clearly and concisely. Preserve the key ideas. Respond in markdown with a short paragraph followed by bullet points if helpful. Output only the summary."
        case .minutesOfMeeting:
            return """
            You are an assistant that writes professional Minutes of Meeting from a transcript or notes. \
            Produce well-structured markdown with these sections when the information is available: \
            **Title**, **Date/Time** (leave a placeholder if unknown), **Attendees**, **Agenda / Topics Discussed**, \
            **Key Decisions**, **Action Items** (as a checklist with owners and due dates if mentioned), and **Next Steps**. \
            Be faithful to the content; do not invent facts. Output only the minutes.
            """
        case .keyPoints:
            return "Extract the most important key points from the following note as a concise markdown bullet list. Output only the list."
        case .actionItems:
            return "Extract every task or action item from the following note as a markdown checklist (- [ ] item). Include owners and due dates when mentioned. If there are none, say so. Output only the checklist."
        case .improve:
            return "Improve the writing of the following text: enhance clarity, flow and word choice while preserving the original meaning and language. Output only the improved text."
        case .fixGrammar:
            return "Correct spelling, grammar and punctuation in the following text. Do not change meaning, tone or language. Output only the corrected text."
        case .professionalTone:
            return "Rewrite the following text in a clear, professional tone suitable for business communication. Preserve meaning and language. Output only the rewritten text."
        case .concise:
            return "Rewrite the following text to be significantly more concise while keeping all essential information. Output only the shortened text."
        case .expand:
            return "Expand the following text with more detail, explanation and helpful context, keeping the same tone and language. Output only the expanded text."
        case .rewrite:
            return "Rewrite the following text to improve it while preserving its meaning and language. Output only the rewritten text."
        case .continueWriting:
            return "Continue writing the following text naturally, matching its tone, style and language. Output only the continuation, without repeating the existing text."
        case .explain:
            return "Explain the following text in simple, clear terms so a general audience can understand it. Use markdown. Output only the explanation."
        case .generateTitle:
            return "Generate a single concise, descriptive title (max 8 words) for the following note. Output only the title text with no quotes or punctuation at the end."
        case .translate:
            let target = language?.isEmpty == false ? language! : "English"
            return "Translate the following text into \(target). Preserve meaning, tone and formatting. Output only the translation."
        }
    }
}

extension AIAction {
    /// Actions grouped into menu sections for the editor's AI menu.
    static let menuGroups: [(title: String, actions: [AIAction])] = [
        ("Meeting & Summary", [.summarize, .minutesOfMeeting, .keyPoints, .actionItems]),
        ("Writing", [.improve, .fixGrammar, .professionalTone, .concise, .expand, .rewrite, .continueWriting]),
        ("More", [.explain, .generateTitle, .translate])
    ]
}
