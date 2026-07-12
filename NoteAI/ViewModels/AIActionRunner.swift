//
//  AIActionRunner.swift
//  NoteAI
//
//  Runs a single AI action and streams the result into `output`. UI observes
//  this to render tokens as they arrive.
//

import Foundation
import Observation

@MainActor
@Observable
final class AIActionRunner {
    enum Status: Equatable { case idle, running, finished, failed }

    private(set) var status: Status = .idle
    private(set) var output = ""
    private(set) var errorMessage: String?

    private let configuration: AIConfigurationService
    private var task: Task<Void, Never>?

    init(configuration: AIConfigurationService) {
        self.configuration = configuration
    }

    var isRunning: Bool { status == .running }

    func start(action: AIAction, input: String, language: String?) {
        cancel()
        output = ""
        errorMessage = nil
        status = .running

        task = Task { [weak self] in
            guard let self else { return }
            do {
                let (provider, model) = try configuration.resolvePreferred(role: action.role)
                let messages = action.messages(input: input, language: language)
                for try await event in provider.streamChat(messages: messages, model: model, options: .default) {
                    if Task.isCancelled { break }
                    if let delta = event.textDelta { output += delta }
                }
                if !Task.isCancelled { status = .finished }
            } catch is CancellationError {
                status = .idle
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                status = .failed
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        if status == .running { status = .idle }
    }
}
