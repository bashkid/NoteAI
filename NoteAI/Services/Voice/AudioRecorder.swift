//
//  AudioRecorder.swift
//  NoteAI
//
//  Records microphone audio to an on-device .m4a file. Exposes recording state,
//  elapsed time and a live input level for the UI. All capture stays local.
//

import Foundation
import AVFoundation
import Observation
import os

@MainActor
@Observable
final class AudioRecorder {
    enum RecorderError: LocalizedError {
        case permissionDenied
        case sessionUnavailable
        case recorderUnavailable

        var errorDescription: String? {
            switch self {
            case .permissionDenied: return "Microphone access is denied. Enable it in Settings to record voice notes."
            case .sessionUnavailable: return "The audio session could not be started."
            case .recorderUnavailable: return "The recorder could not be created."
            }
        }
    }

    private(set) var isRecording = false
    /// Seconds elapsed in the current recording.
    private(set) var elapsed: TimeInterval = 0
    /// Normalized input level 0...1 for a live meter.
    private(set) var level: Float = 0

    private var recorder: AVAudioRecorder?
    private var meterTask: Task<Void, Never>?
    private(set) var fileURL: URL?

    /// Ask for microphone permission. Returns true if granted.
    func requestPermission() async -> Bool {
        #if os(iOS)
        if AVAudioApplication.shared.recordPermission == .granted { return true }
        return await AVAudioApplication.requestRecordPermission()
        #else
        return await AVCaptureDevice.requestAccess(for: .audio)
        #endif
    }

    func start() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")

        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            AppLog.ui.error("Audio session error: \(error, privacy: .public)")
            throw RecorderError.sessionUnavailable
        }
        #endif

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        guard let recorder = try? AVAudioRecorder(url: url, settings: settings) else {
            throw RecorderError.recorderUnavailable
        }
        recorder.isMeteringEnabled = true
        guard recorder.record() else { throw RecorderError.recorderUnavailable }

        self.recorder = recorder
        self.fileURL = url
        self.isRecording = true
        self.elapsed = 0
        startMetering()
    }

    /// Stop recording and return the file URL of the finished recording.
    @discardableResult
    func stop() -> URL? {
        meterTask?.cancel()
        meterTask = nil
        recorder?.stop()
        isRecording = false
        level = 0
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        let url = fileURL
        recorder = nil
        return url
    }

    /// Discard the current recording and delete its file.
    func cancel() {
        let url = stop()
        if let url { try? FileManager.default.removeItem(at: url) }
        fileURL = nil
        elapsed = 0
    }

    private func startMetering() {
        meterTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let recorder = self.recorder else { return }
                recorder.updateMeters()
                // Convert dBFS (-160...0) to a 0...1 scale with a reasonable floor.
                let power = recorder.averagePower(forChannel: 0)
                let normalized = max(0, (power + 60) / 60)
                self.level = normalized
                self.elapsed = recorder.currentTime
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
}
