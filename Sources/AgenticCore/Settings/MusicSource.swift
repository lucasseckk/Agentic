/// Which player the Home tab shows and controls.
public enum MusicSource: String, CaseIterable, Sendable {
    /// The player that is playing; if both are, the one started last.
    case automatic
    case spotify
    case appleMusic

    public static let defaultsKey = "music.source"

    public var title: String {
        switch self {
        case .automatic: "Automatisch"
        case .spotify: "Nur Spotify"
        case .appleMusic: "Nur Apple Music"
        }
    }
}
