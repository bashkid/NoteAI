//
//  ChatConversationView.swift
//  NoteAI
//
//  A single chat conversation: streamed messages, an input bar, and a control
//  for choosing which notes form the context.
//

import SwiftUI

struct ChatConversationView: View {
    let session: ChatSession

    @Environment(AppEnvironment.self) private var appEnv
    @State private var vm: ChatViewModel?
    @State private var isShowingContext = false

    var body: some View {
        Group {
            if let vm {
                conversation(vm)
            } else {
                ProgressView()
            }
        }
        .navigationTitle(session.title)
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingContext = true
                } label: {
                    Label(vm?.contextSummary ?? "Context", systemImage: "doc.on.doc")
                }
            }
        }
        .sheet(isPresented: $isShowingContext) {
            ChatContextPickerView(session: session) { ids, useLibrary in
                vm?.setContext(noteIDs: ids, useLibrary: useLibrary)
            }
        }
        .task {
            if vm == nil {
                vm = ChatViewModel(
                    session: session,
                    chatRepository: appEnv.chatRepository,
                    noteRepository: appEnv.noteRepository,
                    configuration: appEnv.aiConfiguration,
                    semanticIndex: appEnv.semanticIndex
                )
            }
        }
    }

    @ViewBuilder
    private func conversation(_ vm: ChatViewModel) -> some View {
        @Bindable var vm = vm
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: DS.Spacing.md) {
                        ForEach(vm.messages) { message in
                            ChatBubble(message: message)
                                .id(message.id)
                        }
                        if vm.isStreaming {
                            Color.clear.frame(height: 1).id("bottom")
                        }
                    }
                    .padding(DS.Spacing.lg)
                }
                .onChange(of: vm.messages.last?.content) { _, _ in
                    if let last = vm.messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            inputBar(vm)
        }
    }

    private func inputBar(_ vm: ChatViewModel) -> some View {
        @Bindable var vm = vm
        return HStack(alignment: .bottom, spacing: DS.Spacing.sm) {
            TextField("Ask about your notes…", text: $vm.input, axis: .vertical)
                .textFieldStyle(.plain)
                .padding(DS.Spacing.sm)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: DS.Radius.lg))
                .lineLimit(1...6)

            if vm.isStreaming {
                Button {
                    vm.stop()
                } label: {
                    Image(systemName: "stop.circle.fill").font(.title)
                }
            } else {
                Button {
                    vm.send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title)
                }
                .disabled(!vm.canSend)
            }
        }
        .padding(DS.Spacing.md)
        .background(.bar)
    }
}

private struct ChatBubble: View {
    let message: ChatMessage

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(DS.Spacing.md)
            .background(
                isUser ? AnyShapeStyle(Color.accentColor.opacity(0.15)) : AnyShapeStyle(.quaternary.opacity(0.4)),
                in: RoundedRectangle(cornerRadius: DS.Radius.lg)
            )
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            if !isUser { Spacer(minLength: 40) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if message.content.isEmpty {
            ProgressView().controlSize(.small)
        } else if let markdown = try? AttributedString(
            markdown: message.content,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            Text(markdown).textSelection(.enabled)
        } else {
            Text(message.content).textSelection(.enabled)
        }
    }
}
