//
//  WebRenderBlockView.swift
//  NoteAI
//
//  Renders LaTeX equations (KaTeX) and Mermaid diagrams. The source is editable;
//  a rendered preview is shown via a web view. Rendering libraries load from a
//  CDN, so preview requires network access (source is always available offline).
//

import SwiftUI
import WebKit

struct WebRenderBlockView: View {
    @Bindable var block: NoteBlock
    let vm: BlockEditorViewModel
    @FocusState.Binding var focused: UUID?

    private var isEquation: Bool { block.type == .equation }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Image(systemName: block.type.systemImage).foregroundStyle(.secondary)
                TextField(block.type.placeholder, text: $block.text, axis: .vertical)
                    .font(.system(.callout, design: .monospaced))
                    .focused($focused, equals: block.id)
                    .onChange(of: block.text) { vm.textDidChange(in: block) }
            }

            if !block.text.trimmingCharacters(in: .whitespaces).isEmpty {
                WebRenderView(html: isEquation ? Self.equationHTML(block.text) : Self.mermaidHTML(block.text))
                    .frame(minHeight: isEquation ? 60 : 200)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
            }
        }
        .padding(DS.Spacing.md)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    static func equationHTML(_ latex: String) -> String {
        let escaped = latex.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "`", with: "\\`")
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
        <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.9/dist/katex.min.css">
        <script src="https://cdn.jsdelivr.net/npm/katex@0.16.9/dist/katex.min.js"></script>
        <style>body{font-size:20px;margin:8px;font-family:-apple-system;color:#111}@media(prefers-color-scheme:dark){body{color:#eee;background:transparent}}</style>
        </head><body><span id="m"></span>
        <script>try{katex.render(`\(escaped)`,document.getElementById('m'),{throwOnError:false,displayMode:true})}catch(e){document.getElementById('m').textContent=`\(escaped)`}</script>
        </body></html>
        """
    }

    static func mermaidHTML(_ source: String) -> String {
        let escaped = source.replacingOccurrences(of: "`", with: "\\`")
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
        <script src="https://cdn.jsdelivr.net/npm/mermaid@10/dist/mermaid.min.js"></script>
        <style>body{margin:0;font-family:-apple-system}.mermaid{background:transparent}</style>
        </head><body><pre class="mermaid">\(escaped)</pre>
        <script>mermaid.initialize({startOnLoad:true,theme:'default'});</script>
        </body></html>
        """
    }
}

#if os(iOS)
private struct WebRenderView: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled = true
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        uiView.loadHTMLString(html, baseURL: nil)
    }
}
#elseif os(macOS)
private struct WebRenderView: NSViewRepresentable {
    let html: String
    func makeNSView(context: Context) -> WKWebView { WKWebView() }
    func updateNSView(_ nsView: WKWebView, context: Context) {
        nsView.loadHTMLString(html, baseURL: nil)
    }
}
#else
private struct WebRenderView: View {
    let html: String
    var body: some View { EmptyView() }
}
#endif
