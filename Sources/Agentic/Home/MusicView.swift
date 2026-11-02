import SwiftUI

/// Selected music playback shown in the Home tab.
struct MusicView: View {
    let service: MusicService

    var body: some View {
        Group {
            if service.hasTrack {
                HStack(spacing: Theme.Metrics.rowSpacing) {
                    artwork
                    VStack(alignment: .leading, spacing: Theme.Metrics.rowSpacing) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(service.title)
                                .font(Theme.Fonts.title)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(service.artist)
                                .font(Theme.Fonts.body)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                        .lineLimit(1)
                        controls
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("Keine Musik")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var artwork: some View {
        AsyncImage(url: service.artworkURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            RoundedRectangle(cornerRadius: Theme.Metrics.artworkRadius)
                .fill(Theme.Colors.fill)
        }
        .frame(width: Theme.Metrics.artworkSize, height: Theme.Metrics.artworkSize)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.artworkRadius))
    }

    private var controls: some View {
        HStack(spacing: Theme.Metrics.rowSpacing) {
            control("backward.fill", label: "Vorheriger Titel", action: service.previous)
            control(service.isPlaying ? "pause.fill" : "play.fill", label: "Wiedergabe", action: service.playPause)
            control("forward.fill", label: "Nächster Titel", action: service.next)
        }
    }

    private func control(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: Theme.Metrics.iconSize + 3))
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
