//
//  MediaBlockView.swift
//  NoteAI
//
//  Renders and populates image / video / audio / file blocks. Media is stored as
//  an `Attachment` on the note and referenced by the block. Everything stays on
//  device.
//

import SwiftUI
import PhotosUI
import AVKit
import AVFoundation
import UniformTypeIdentifiers

struct MediaBlockView: View {
    @Bindable var block: NoteBlock
    let vm: BlockEditorViewModel

    @State private var photoItem: PhotosPickerItem?
    @State private var isImporting = false

    var body: some View {
        Group {
            if let attachment = vm.attachment(for: block), let data = attachment.data {
                filled(attachment, data)
            } else {
                placeholder
            }
        }
        .padding(.vertical, DS.Spacing.xs)
    }

    // MARK: Filled

    @ViewBuilder
    private func filled(_ attachment: Attachment, _ data: Data) -> some View {
        switch block.type {
        case .image:
            imageView(data)
        case .video:
            videoView(attachment)
        case .audio:
            AudioPlayerView(data: data, title: attachment.filename)
        default:
            fileChip(attachment)
        }
    }

    @ViewBuilder
    private func imageView(_ data: Data) -> some View {
        #if canImport(UIKit)
        if let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        } else {
            fileChipFallback("Image")
        }
        #else
        fileChipFallback("Image")
        #endif
    }

    @ViewBuilder
    private func videoView(_ attachment: Attachment) -> some View {
        if let url = temporaryURL(for: attachment) {
            VideoPlayer(player: AVPlayer(url: url))
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        } else {
            fileChipFallback("Video")
        }
    }

    private func fileChip(_ attachment: Attachment) -> some View {
        Label(attachment.filename, systemImage: attachment.kind.systemImage)
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private func fileChipFallback(_ label: String) -> some View {
        Label(label, systemImage: block.type.systemImage)
            .foregroundStyle(.secondary)
    }

    // MARK: Placeholder / pickers

    @ViewBuilder
    private var placeholder: some View {
        if block.type == .image {
            PhotosPicker(selection: $photoItem, matching: .images) {
                pickerLabel("Choose an image", systemImage: "photo.badge.plus")
            }
            .onChange(of: photoItem) { _, newValue in
                guard let newValue else { return }
                Task { await loadPhoto(newValue) }
            }
        } else {
            Button {
                isImporting = true
            } label: {
                pickerLabel("Add \(block.type.displayName.lowercased())", systemImage: block.type.systemImage)
            }
            .buttonStyle(.plain)
            .fileImporter(isPresented: $isImporting, allowedContentTypes: allowedTypes) { result in
                if case let .success(url) = result { importFile(url) }
            }
        }
    }

    private func pickerLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(DS.Spacing.lg)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private var allowedTypes: [UTType] {
        switch block.type {
        case .video: return [.movie, .video, .mpeg4Movie]
        case .audio: return [.audio, .mp3, .wav, .mpeg4Audio]
        default: return [.item]
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        vm.attachMedia(data: data, filename: "image.jpg", kind: .image, to: block)
    }

    private func importFile(_ url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        let kind: AttachmentKind = block.type == .video ? .video : (block.type == .audio ? .audio : .file)
        vm.attachMedia(data: data, filename: url.lastPathComponent, kind: kind, to: block)
    }

    /// Write attachment bytes to a temp file so AVPlayer can stream them.
    private func temporaryURL(for attachment: Attachment) -> URL? {
        guard let data = attachment.data else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(attachment.id.uuidString)
            .appendingPathExtension((attachment.filename as NSString).pathExtension.isEmpty ? "mov" : (attachment.filename as NSString).pathExtension)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? data.write(to: url)
        }
        return url
    }
}

/// Minimal audio playback control backed by an in-memory buffer.
private struct AudioPlayerView: View {
    let data: Data
    let title: String
    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Button {
                toggle()
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.largeTitle)
            }
            .buttonStyle(.plain)
            Label(title, systemImage: "waveform").lineLimit(1)
            Spacer()
        }
        .padding(DS.Spacing.md)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: DS.Radius.md))
        .onDisappear { player?.stop() }
    }

    private func toggle() {
        if isPlaying {
            player?.pause()
            isPlaying = false
            return
        }
        if player == nil {
            player = try? AVAudioPlayer(data: data)
        }
        player?.play()
        isPlaying = true
    }
}
