/// Playback state shared by supported music players.
public enum MusicPlaybackState: Equatable, Sendable {
    case playing
    case paused
    case stopped

    public init(playerValue: String) {
        switch playerValue.lowercased() {
        case "playing": self = .playing
        case "paused": self = .paused
        default: self = .stopped
        }
    }

    public var isPlaying: Bool { self == .playing }
}
