//
//  SettingsView.swift
//  NoteAI
//
//  App settings. For now this focuses on AI provider configuration (Phase 17
//  expands it to appearance, editor, storage, etc.). Keys are stored in the
//  Keychain; nothing is sent anywhere until you explicitly run an AI action.
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss

    // Bumped after returning from a provider screen to refresh status rows.
    @State private var refreshToken = 0

    private var configuration: AIConfigurationService { appEnv.aiConfiguration }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let model = configuration.defaultModel {
                        LabeledContent("Default Model") {
                            VStack(alignment: .trailing) {
                                Text(model.kind.displayName).font(.subheadline)
                                Text(model.modelID).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Label("No AI model configured", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Default AI Model")
                } footer: {
                    Text("Actions like Summarize and Minutes of Meeting use this model. Pick a provider below, add its API key, then set a model as default.")
                }

                Section("AI Providers") {
                    ForEach(AIProviderCatalog.all) { descriptor in
                        NavigationLink {
                            ProviderConfigView(kind: descriptor.kind)
                        } label: {
                            providerRow(descriptor)
                        }
                    }
                }

                Section {
                    LabeledContent("Privacy", value: "Local-first")
                } footer: {
                    Text("Your notes stay on this device. Content is only sent to a provider when you run an AI action.")
                }
            }
            .id(refreshToken)
            .navigationTitle("Settings")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { refreshToken += 1 }
        }
    }

    private func providerRow(_ descriptor: AIProviderDescriptor) -> some View {
        HStack {
            Text(descriptor.displayName)
            if descriptor.isLocal {
                Text("Local")
                    .font(.caption2)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
            }
            Spacer()
            if configuration.isEnabled(descriptor.kind) && configuration.isConfigured(descriptor.kind) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
    }
}
