//
//  SpeechTranscriptionService.swift
//  NoteAI
//
//  On-device speech-to-text using the iOS 26 `SpeechAnalyzer` / `SpeechTranscriber`
//  API. Transcription runs entirely on the device — audio never leaves it — which
//  fits the app's privacy-first thesis. Required language assets are downloaded
//  and managed by the system on first use.
//

import Foundation
import AVFoundation
import Speech
import os

nonisolated enum TranscriptionError: LocalizedError {
    case unsupportedLocale
    case assetsUnavailable
    case audioUnreadable

    var errorDescription: String? {
        switch self {
        case .unsupportedLocale: return "Transcription isn't available for your language yet."
        case .assetsUnavailable: return "The transcription model could not be installed."
        case .audioUnreadable: return "The recording could not be read for transcription."
        }
    }
}

nonisolated protocol TranscriptionServiceProtocol: Sendable {
    /// Whether transcription is supported for the given locale on this device.
    func isSupported(locale: Locale) async -> Bool
    /// Transcribe an audio file to plain text.
    func transcribe(fileURL: URL, locale: Locale) async throws -> String
}

nonisolated struct SpeechTranscriptionService: TranscriptionServiceProtocol {

    func isSupported(locale: Locale) async -> Bool {
        await SpeechTranscriber.supportedLocale(equivalentTo: locale) != nil
    }

    func transcribe(fileURL: URL, locale: Locale) async throws -> String {
        guard let supportedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
            throw TranscriptionError.unsupportedLocale
        }

        let transcriber = SpeechTranscriber(locale: supportedLocale, preset: .transcription)

        // Ensure the language model assets are installed (no-op if already present).
        do {
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await request.downloadAndInstall()
            }
        } catch {
            AppLog.ai.error("Transcription asset install failed: \(error, privacy: .public)")
            throw TranscriptionError.assetsUnavailable
        }

        guard let audioFile = try? AVAudioFile(forReading: fileURL) else {
            throw TranscriptionError.audioUnreadable
        }

        let analyzer = SpeechAnalyzer(modules: [transcriber])

        // Collect results concurrently while the analyzer consumes the file.
        let collector = Task { () -> String in
            var transcript = AttributedString()
            for try await result in transcriber.results {
                transcript += result.text
            }
            return String(transcript.characters)
        }

        do {
            if let lastSample = try await analyzer.analyzeSequence(from: audioFile) {
                try await analyzer.finalizeAndFinish(through: lastSample)
            } else {
                try await analyzer.cancelAndFinishNow()
            }
        } catch {
            collector.cancel()
            throw error
        }

        let transcript = try await collector.value
        return transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
