//
//  NotePagesLinksView.swift
//  NoteAI
//
//  Shows a note's nested sub-pages, its outgoing `[[wiki]]` links, and the
//  backlinks that reference it. Tapping any entry opens that note.
//

import SwiftUI

struct NotePagesLinksView: View {
    let note: Note
    var onOpen: (Note) -> Void

    @Environment(AppEnvironment.self) private var appEnv
    @State private var outgoing: [BacklinkService.OutgoingLink] = []
    @State private var backlinks: [Note] = []

    private var childPages: [Note] {
        note.children
            .filter { $0.status == .active }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            subpagesSection
            if !outgoing.isEmpty { linksSection }
            if !backlinks.isEmpty { backlinksSection }
        }
        .padding(.top, DS.Spacing.lg)
        .task { refresh() }
        .onChange(of: note.updatedAt) { refresh() }
    }

    // MARK: Sections

    private var subpagesSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader("Sub-pages", systemImage: "doc.on.doc")
            ForEach(childPages) { child in
                pageRow(child, icon: child.iconName ?? "doc.text")
            }
            Button {
                let child = appEnv.noteRepository.createSubpage(of: note)
                onOpen(child)
            } label: {
                Label("Add sub-page", systemImage: "plus")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }

    private var linksSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader("Links", systemImage: "arrow.up.right.square")
            ForEach(outgoing) { link in
                if let target = link.target {
                    pageRow(target, icon: "link")
                } else {
                    Button {
                        let created = appEnv.noteRepository.createNote(titled: link.title)
                        onOpen(created)
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle").foregroundStyle(.secondary)
                            Text(link.title)
                            Text("Create").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var backlinksSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader("Backlinks", systemImage: "arrow.turn.down.left")
            ForEach(backlinks) { linking in
                pageRow(linking, icon: "arrow.turn.down.left")
            }
        }
    }

    // MARK: Rows

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func pageRow(_ note: Note, icon: String) -> some View {
        Button {
            onOpen(note)
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: icon).foregroundStyle(Color.accentColor)
                Text(note.displayTitle).lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func refresh() {
        let service = BacklinkService(noteRepository: appEnv.noteRepository)
        outgoing = service.outgoingLinks(for: note)
        backlinks = service.backlinks(to: note)
    }
}
