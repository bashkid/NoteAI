//
//  ChatView.swift
//  NoteAI
//
//  Chat home: history of sessions with the ability to start a new conversation.
//

import SwiftUI
import SwiftData

struct ChatView: View {
    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \ChatSession.updatedAt, order: .reverse) private var sessions: [ChatSession]
    @State private var path: [ChatSession] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    Button {
                        let session = appEnv.chatRepository.createSession()
                        path = [session]
                    } label: {
                        Label("New Chat", systemImage: "plus.bubble")
                    }
                }

                if !sessions.isEmpty {
                    Section("History") {
                        ForEach(sessions) { session in
                            NavigationLink(value: session) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(session.title).lineLimit(1)
                                    Text(session.updatedAt.listTimestamp)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete(perform: deleteSessions)
                    }
                }
            }
            .navigationTitle("Assistant")
            .inlineNavigationTitle()
            .navigationDestination(for: ChatSession.self) { session in
                ChatConversationView(session: session)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .overlay {
                if sessions.isEmpty {
                    ContentUnavailableView {
                        Label("Chat with your notes", systemImage: "sparkles")
                    } description: {
                        Text("Start a conversation and choose which notes the assistant can use as context.")
                    }
                }
            }
        }
    }

    private func deleteSessions(_ offsets: IndexSet) {
        for index in offsets { appEnv.chatRepository.delete(sessions[index]) }
    }
}
