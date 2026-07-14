//
//  BookmarkBlockView.swift
//  NoteAI
//
//  A web bookmark block: enter a URL and render a native rich link preview.
//

import SwiftUI
import LinkPresentation

struct BookmarkBlockView: View {
    @Bindable var block: NoteBlock
    let vm: BlockEditorViewModel

    @State private var draft = ""

    var body: some View {
        if let urlString = block.urlString, let url = URL(string: urlString), !urlString.isEmpty {
            LinkPreview(url: url)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.xs)
        } else {
            HStack {
                Image(systemName: "globe").foregroundStyle(.secondary)
                TextField("Paste a link…", text: $draft)
                    .textFieldStyle(.plain)
                    .autocapitalizationDisabled()
                    .autocorrectionDisabled()
                    .onSubmit { commit() }
                Button("Add") { commit() }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(DS.Spacing.md)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: DS.Radius.md))
        }
    }

    private func commit() {
        var value = draft.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty else { return }
        if !value.lowercased().hasPrefix("http") { value = "https://" + value }
        vm.setURL(value, on: block)
    }
}

#if canImport(UIKit)
private struct LinkPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> LPLinkView {
        let view = LPLinkView(url: url)
        LPMetadataProvider().startFetchingMetadata(for: url) { metadata, _ in
            guard let metadata else { return }
            Task { @MainActor in view.metadata = metadata }
        }
        return view
    }

    func updateUIView(_ uiView: LPLinkView, context: Context) {}
}
#else
private struct LinkPreview: View {
    let url: URL
    var body: some View {
        Link(destination: url) {
            Label(url.absoluteString, systemImage: "globe")
                .padding(DS.Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: DS.Radius.md))
        }
    }
}
#endif
