//
//  AIActionResultView.swift
//  NoteAI
//
//  Presents a running AI action: streams the result, then offers to apply it to
//  the note (replace / append / use as title) or copy it.
//

import SwiftUI

struct AIActionResultView: View {
    let action: AIAction
    let input: String
    /// Called when the user applies the generated text.
    var onApply: (AIAction.ApplyMode, String) -> Void

    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss

    @State private var runner: AIActionRunner?
    @State private var language = "English"
    @State private var didStart = false

    var body: some View {
        NavigationStack {
            Group {
                if let runner {
                    content(runner)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(action.title)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        runner?.cancel()
                        dismiss()
                    }
                }
                if runner?.isRunning == true {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Stop") { runner?.cancel() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { applyBar }
        }
        .task {
            if runner == nil {
                runner = AIActionRunner(configuration: appEnv.aiConfiguration)
            }
            // Auto-run unless we need the user to choose a language first.
            if !didStart && !action.requiresLanguage {
                didStart = true
                runner?.start(action: action, input: input, language: nil)
            }
        }
    }

    @ViewBuilder
    private func content(_ runner: AIActionRunner) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if action.requiresLanguage {
                    HStack {
                        TextField("Target language", text: $language)
                            .textFieldStyle(.roundedBorder)
                        Button("Translate") {
                            didStart = true
                            runner.start(action: action, input: input, language: language)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(runner.isRunning)
                    }
                }

                if let error = runner.errorMessage {
                    errorCard(error)
                }

                if runner.isRunning && runner.output.isEmpty {
                    HStack(spacing: DS.Spacing.sm) {
                        ProgressView()
                        Text("Thinking…").foregroundStyle(.secondary)
                    }
                }

                if !runner.output.isEmpty {
                    Text(LocalizedStringKey(runner.output))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(DS.Spacing.lg)
        }
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label("Couldn’t complete", systemImage: "exclamationmark.triangle")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.md)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    @ViewBuilder
    private var applyBar: some View {
        if let runner, runner.status == .finished, !runner.output.isEmpty {
            HStack(spacing: DS.Spacing.md) {
                Button {
                    #if os(iOS)
                    UIPasteboard.general.string = runner.output
                    #endif
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Spacer()

                switch action.defaultApply {
                case .title:
                    applyButton("Use as Title", .title, runner.output)
                case .replace:
                    applyButton("Append", .append, runner.output, prominent: false)
                    applyButton("Replace", .replace, runner.output)
                case .append:
                    applyButton("Replace", .replace, runner.output, prominent: false)
                    applyButton("Append", .append, runner.output)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .background(.bar)
        }
    }

    private func applyButton(_ title: String, _ mode: AIAction.ApplyMode, _ text: String, prominent: Bool = true) -> some View {
        Button(title) {
            onApply(mode, text)
            dismiss()
        }
        .buttonStyle(prominent ? AnyButtonStyle(.borderedProminent) : AnyButtonStyle(.bordered))
    }
}

/// Type-erased button style so we can choose prominence dynamically.
private struct AnyButtonStyle: PrimitiveButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: PrimitiveButtonStyle>(_ style: S) {
        make = { config in AnyView(Button(config).buttonStyle(style)) }
    }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
