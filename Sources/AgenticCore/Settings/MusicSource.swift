/// Which player the Home tab shows and controls.
public enum MusicSource: String, CaseIterable, Sendable {
    /// The player that is playing; if both are, the one started last.
    case automatic
    case spotify
    case appleMusic

    public static let defaultsKey = "music.source"

    /// Resolves the player shown by the Home tab without touching either app.
    public static func selectedPlayer(
        preference: MusicSource,
        spotifyState: MusicPlaybackState,
        appleMusicState: MusicPlaybackState,
        lastStarted: MusicSource?
    ) -> MusicSource {
        guard preference == .automatic else { return preference }
        switch (spotifyState.isPlaying, appleMusicState.isPlaying) {
        case (true, true):
            return lastStarted == .appleMusic ? .appleMusic : .spotify
        case (true, false):
            return .spotify
        case (false, true):
            return .appleMusic
        case (false, false):
            if lastStarted == .spotify, spotifyState != .stopped { return .spotify }
            if lastStarted == .appleMusic, appleMusicState != .stopped { return .appleMusic }
            return spotifyState == .stopped && appleMusicState == .paused ? .appleMusic : .spotify
        }
    }

    public var title: String {
        switch self {
        case .automatic: "Automatisch"
        case .spotify: "Nur Spotify"
        case .appleMusic: "Nur Apple Music"
        }
    }
}
