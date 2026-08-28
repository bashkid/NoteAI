//
//  VoiceNoteView.swift
//  NoteAI
//
//  The voice-note capture sheet: record, transcribe on-device, optionally
//  summarize with AI, then save as a note with the audio attached.
//

import SwiftUI

struct VoiceNoteView: View {
    /// Folder the new note should be created in (from the current scope).
    let folder: Folder?
    /// Called with the saved note so the caller can select it.
    var onSave: (Note) -> Void

    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss
    @State private var model: VoiceNoteViewModel?

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    content(model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Voice Note")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        model?.discard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!(model?.hasRecording ?? false) || (model?.isBusy ?? false))
                }
            }
        }
        .task {
            if model == nil {
                model = VoiceNoteViewModel(
                    noteRepository: appEnv.noteRepository,
                    blockRepository: appEnv.blockRepository,
                    aiConfiguration: appEnv.aiConfiguration
                )
            }
        }
        .interactiveDismissDisabled(model?.phase == .recording)
    }

    @ViewBuilder
    private func content(_ model: VoiceNoteViewModel) -> some View {
        @Bindable var model = model
        ScrollView {
            VStack(spacing: DS.Spacing.xl) {
                recorder(model)

                if model.aiTranscriptionAvailable {
                    Toggle(isOn: $model.useAICloudTranscription) {
                        Label("Transcribe with AI", systemImage: "sparkles")
                            .font(.subheadline)
                    }
                    .onChange(of: model.useAICloudTranscription) { _, _ in
                        Task { await model.retranscribe() }
                    }
                }

                if let error = model.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DS.Spacing.md)
                        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md))
                }

                if !model.transcript.isEmpty {
                    Button {
                        Task {
                            if let note = await model.createMeetingNote(in: folder) {
                                onSave(note)
                                dismiss()
                            }
                        }
                    } label: {
                        Label("Create Meeting Notes", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!model.canCreateMeetingNotes)

                    transcriptSection(model)
                }

                if let summary = model.summary, !summary.isEmpty {
                    summarySection(summary)
                }
            }
            .padding(DS.Spacing.lg)
        }
    }

    // MARK: Recorder

    @ViewBuilder
    private func recorder(_ model: VoiceNoteViewModel) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            Text(timeString(model.recorder.elapsed))
                .font(.system(size: 44, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())

            recordButton(model)

            Text(statusText(model))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.lg)
    }

    @ViewBuilder
    private func recordButton(_ model: VoiceNoteViewModel) -> some View {
        switch model.phase {
        case .transcribing, .summarizing:
            ProgressView()
                .controlSize(.large)
                .frame(width: 96, height: 96)
        default:
            let isRecording = model.phase == .recording
            Button {
                Task {
                    if isRecording {
                        await model.stopAndTranscribe()
                    } else {
                        await model.startRecording()
                    }
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(isRecording ? Color.red.opacity(0.15) : Color.accentColor.opacity(0.15))
                        .frame(width: 96, height: 96)
                        .scaleEffect(isRecording ? 1 + CGFloat(model.recorder.level) * 0.4 : 1)
                        .animation(.easeOut(duration: 0.1), value: model.recorder.level)
                    Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(isRecording ? .red : Color.accentColor)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isRecording ? "Stop recording" : "Start recording")
        }
    }

    // MARK: Sections

    @ViewBuilder
    private func transcriptSection(_ model: VoiceNoteViewModel) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Label("Transcript", systemImage: "text.quote")
                    .font(.headline)
                Spacer()
                Button {
                    Task { await model.summarize() }
                } label: {
                    Label("Summarize", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!model.canSummarize)
            }
            Text(model.transcript)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(DS.Spacing.md)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private func summarySection(_ summary: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label("AI Summary", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(Color.accentColor)
            Text(summary)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(DS.Spacing.md)
        .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    // MARK: Helpers

    private func save() {
        guard let model else { return }
        let note = model.save(in: folder)
        onSave(note)
        dismiss()
    }

    private func statusText(_ model: VoiceNoteViewModel) -> String {
        switch model.phase {
        case .idle: return "Tap to start recording"
        case .recording: return "Recording… tap to stop"
        case .transcribing:
            return (model.useAICloudTranscription && model.aiTranscriptionAvailable) ? "Transcribing with AI…" : "Transcribing on device…"
        case .summarizing: return "Summarizing…"
        case .ready: return model.transcript.isEmpty ? "Ready to save" : "Review, summarize, or save"
        }
    }

    private func timeString(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
