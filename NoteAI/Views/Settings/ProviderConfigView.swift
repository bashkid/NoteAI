//
//  ProviderConfigView.swift
//  NoteAI
//
//  Configure a single AI provider: API key (Keychain), optional custom endpoint,
//  model discovery, and setting a default model for AI actions.
//

import SwiftUI

struct ProviderConfigView: View {
    let kind: AIProviderKind

    @Environment(AppEnvironment.self) private var appEnv

    @State private var apiKey = ""
    @State private var baseURL = ""
    @State private var manualModel = ""
    @State private var models: [AIModel] = []
    @State private var selectedModelID: String?
    @State private var isLoading = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?

    private var descriptor: AIProviderDescriptor { AIProviderCatalog.descriptor(for: kind) }
    private var configuration: AIConfigurationService { appEnv.aiConfiguration }

    private var chosenModel: String? {
        let manual = manualModel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !manual.isEmpty { return manual }
        return selectedModelID
    }

    var body: some View {
        Form {
            if !descriptor.notes.isEmpty {
                Section { Text(descriptor.notes).font(.footnote).foregroundStyle(.secondary) }
            }

            if descriptor.requiresAPIKey {
                Section("API Key") {
                    SecureField("Paste your \(kind.displayName) API key", text: $apiKey)
                        .autocapitalizationDisabled()
                        .autocorrectionDisabled()
                }
            }

            if descriptor.allowsCustomEndpoint {
                Section("Endpoint") {
                    TextField(descriptor.defaultBaseURL.isEmpty ? "https://…" : descriptor.defaultBaseURL, text: $baseURL)
                        .autocapitalizationDisabled()
                        .autocorrectionDisabled()
                }
            }

            Section("Model") {
                if descriptor.supportsModelDiscovery {
                    Button {
                        Task { await loadModels() }
                    } label: {
                        HStack {
                            Label("Load Available Models", systemImage: "arrow.down.circle")
                            if isLoading { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(isLoading)

                    if !models.isEmpty {
                        Picker("Model", selection: $selectedModelID) {
                            Text("None").tag(String?.none)
                            ForEach(models) { model in
                                Text(model.displayName).tag(Optional(model.id))
                            }
                        }
                    }
                }
                TextField("Or enter a model name", text: $manualModel)
                    .autocapitalizationDisabled()
                    .autocorrectionDisabled()
            }

            if let errorMessage {
                Section { Text(errorMessage).font(.footnote).foregroundStyle(.red) }
            }
            if let statusMessage {
                Section { Label(statusMessage, systemImage: "checkmark.circle").font(.footnote).foregroundStyle(.green) }
            }

            Section {
                Button("Save Key & Endpoint") { saveCredentials() }
                Button("Set as Default AI Model") { setDefault() }
                    .disabled(chosenModel == nil)
            }

            Section {
                Button("Set as Transcription Model") { setTranscription() }
                    .disabled(chosenModel == nil)
            } footer: {
                Text("Use a speech-to-text model here (e.g. whisper-1, whisper-large-v3) for higher-quality voice-note transcription than the on-device recognizer.")
            }
        }
        .navigationTitle(kind.displayName)
        .inlineNavigationTitle()
        .task { loadExisting() }
    }

    // MARK: Actions

    private func loadExisting() {
        apiKey = ((try? configuration.apiKey(for: kind)) ?? nil) ?? ""
        baseURL = configuration.config(for: kind).customBaseURL ?? ""
        models = configuration.cachedModels(for: kind)
        if let model = configuration.defaultModel, model.kind == kind {
            selectedModelID = models.contains { $0.id == model.modelID } ? model.modelID : nil
            if selectedModelID == nil { manualModel = model.modelID }
        }
    }

    private func saveCredentials() {
        do {
            if descriptor.requiresAPIKey {
                try configuration.setAPIKey(apiKey, for: kind)
            }
            configuration.setCustomBaseURL(baseURL.isEmpty ? nil : baseURL, for: kind)
            errorMessage = nil
            statusMessage = "Saved."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadModels() async {
        saveCredentials()
        isLoading = true
        errorMessage = nil
        statusMessage = nil
        do {
            models = try await configuration.refreshModels(for: kind)
            statusMessage = models.isEmpty ? "No models returned." : "Loaded \(models.count) models."
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }

    private func setDefault() {
        guard let model = chosenModel else { return }
        saveCredentials()
        configuration.setDefaultModel(kind: kind, modelID: model)
        statusMessage = "\(kind.displayName) · \(model) is now the default AI model."
    }

    private func setTranscription() {
        guard let model = chosenModel else { return }
        saveCredentials()
        configuration.setTranscriptionModel(kind: kind, modelID: model)
        statusMessage = "\(kind.displayName) · \(model) is now the transcription model."
    }
}
