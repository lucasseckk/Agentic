import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// In-memory clipboard history and fifteen-minute file shelf.
struct ShelfView: View {
    @Environment(IslandModel.self) private var model
    @State private var isDropTargeted = false

    private var service: ShelfService { model.shelfService }

    var body: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            clipboardColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle()
                .fill(Theme.Colors.fill)
                .frame(width: 1)
            fileColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var clipboardColumn: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
            Text("Zwischenablage")
                .font(Theme.Fonts.title)
                .foregroundStyle(Theme.Colors.textPrimary)
            if service.clipboardEntries.isEmpty {
                emptyState("Noch nichts kopiert")
            } else {
                ScrollView {
                    LazyVStack(spacing: Theme.Metrics.rowSpacing) {
                        ForEach(service.clipboardEntries) { entry in
                            clipboardRow(entry)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
    }

    private var fileColumn: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
            Text("Dateien")
                .font(Theme.Fonts.title)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Dateien hier ablegen")
                .font(Theme.Fonts.body)
                .foregroundStyle(isDropTargeted ? Theme.Colors.accent : Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.Metrics.rowHeight)
                .background(isDropTargeted ? Theme.Colors.accent.opacity(0.15) : Theme.Colors.fill, in: .capsule)
            if let message = service.message {
                Text(message)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.statusRed)
            } else if service.files.isEmpty {
                emptyState("Keine Dateien")
            } else {
                ScrollView {
                    LazyVStack(spacing: Theme.Metrics.rowSpacing) {
                        ForEach(service.files) { file in
                            fileRow(file)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        // The whole right half takes drops, not only the hint capsule.
        .contentShape(.rect)
        .onDrop(
            of: [UTType.fileURL.identifier, UTType.url.identifier, UTType.data.identifier],
            isTargeted: $isDropTargeted,
            perform: service.importProviders
        )
    }

    private func clipboardRow(_ entry: ClipboardEntry) -> some View {
        Button {
            service.copyAgain(entry)
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                clipboardPreview(entry)
                    .frame(width: Theme.Metrics.iconSize, height: Theme.Metrics.iconSize)
                Text(entry.title)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: Theme.Metrics.rowSpacing)
                Image(systemName: service.confirmedClipboardID == entry.id ? "checkmark" : "doc.on.doc")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(service.confirmedClipboardID == entry.id ? Theme.Colors.statusGreen : Theme.Colors.textTertiary)
            }
            .frame(height: Theme.Metrics.rowHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.title) erneut kopieren")
    }

    @ViewBuilder
    private func clipboardPreview(_ entry: ClipboardEntry) -> some View {
        switch entry.content {
        case .text:
            Image(systemName: "text.alignleft")
                .foregroundStyle(Theme.Colors.textSecondary)
        case .url:
            Image(systemName: "link")
                .foregroundStyle(Theme.Colors.accent)
        case let .image(data):
            if let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(.rect(cornerRadius: Theme.Metrics.artworkRadius))
            }
        }
    }

    private func fileRow(_ file: ShelfFile) -> some View {
        Button {
            service.reveal(file)
        } label: {
            HStack(spacing: Theme.Metrics.rowSpacing) {
                Image(systemName: "doc")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(width: Theme.Metrics.iconSize)
                Text(file.name)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: Theme.Metrics.rowSpacing)
                Text(file.expiresAt, style: .timer)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .frame(height: Theme.Metrics.rowHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onDrag { NSItemProvider(contentsOf: file.url) ?? NSItemProvider() }
        .accessibilityLabel("\(file.name) im Finder zeigen")
    }

    private func emptyState(_ title: String) -> some View {
        Text(title)
            .font(Theme.Fonts.body)
            .foregroundStyle(Theme.Colors.textTertiary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
