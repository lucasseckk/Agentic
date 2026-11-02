import AgenticCore
import AppKit
import Foundation
import Observation

/// Reads and controls the selected music player without launching it.
@MainActor
@Observable
final class MusicService: NSObject {
    private var spotify = PlayerSnapshot()
    private var appleMusic = PlayerSnapshot()
    private var lastStarted: MusicSource?
    /// Any defaults write lands here; only a new music source needs AppleScript calls.
    @ObservationIgnored private var loadedSource: String?

    var title: String { selectedSnapshot.title }
    var artist: String { selectedSnapshot.artist }
    var artworkURL: URL? { selectedSnapshot.artworkURL }
    var playbackState: MusicPlaybackState { selectedSnapshot.state }
    var isPlaying: Bool { playbackState.isPlaying }
    var hasTrack: Bool { !title.isEmpty }

    override init() {
        super.init()
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(spotifyChanged),
            name: .spotifyPlaybackStateChanged,
            object: nil
        )
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(appleMusicChanged),
            name: .appleMusicPlayerInfo,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sourceMayHaveChanged),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
        reload()
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    func playPause() { run("playpause") }
    func next() { run("next track") }
    func previous() { run("previous track") }

    @objc nonisolated private func sourceMayHaveChanged() {
        Task { @MainActor [weak self] in
            guard let self, UserDefaults.standard.string(forKey: MusicSource.defaultsKey) != self.loadedSource else { return }
            self.reload()
        }
    }

    @objc nonisolated private func spotifyChanged() {
        Task { @MainActor [weak self] in self?.playerChanged(SpotifyPlayer()) }
    }

    @objc nonisolated private func appleMusicChanged() {
        Task { @MainActor [weak self] in self?.playerChanged(AppleMusicPlayer()) }
    }

    private func reload() {
        loadedSource = UserDefaults.standard.string(forKey: MusicSource.defaultsKey)
        switch preference {
        case .automatic:
            refresh(SpotifyPlayer())
            refresh(AppleMusicPlayer())
        case .spotify:
            refresh(SpotifyPlayer())
        case .appleMusic:
            refresh(AppleMusicPlayer())
        }
    }

    private func playerChanged(_ player: any MusicPlayer) {
        guard preference == .automatic || preference == player.source else { return }
        refresh(player, recordsStart: true)
    }

    private func refresh(_ player: any MusicPlayer, recordsStart: Bool = false) {
        let previous = snapshot(for: player.source)
        let updated: PlayerSnapshot
        if player.isRunning,
           let result = execute(player.trackScript, player: player.source),
           let snapshot = player.snapshot(from: result) {
            updated = snapshot
        } else {
            updated = PlayerSnapshot()
        }
        setSnapshot(updated, for: player.source)
        if recordsStart, !previous.state.isPlaying, updated.state.isPlaying {
            lastStarted = player.source
        }
    }

    private func run(_ command: String) {
        let player: any MusicPlayer = selectedSource == .appleMusic ? AppleMusicPlayer() : SpotifyPlayer()
        guard player.isRunning else { return }
        _ = execute(player.commandScript(command), player: player.source)
    }

    private var preference: MusicSource {
        MusicSource(rawValue: loadedSource ?? "") ?? .automatic
    }

    private var selectedSource: MusicSource {
        MusicSource.selectedPlayer(
            preference: preference,
            spotifyState: spotify.state,
            appleMusicState: appleMusic.state,
            lastStarted: lastStarted
        )
    }

    private var selectedSnapshot: PlayerSnapshot {
        selectedSource == .appleMusic ? appleMusic : spotify
    }

    private func snapshot(for source: MusicSource) -> PlayerSnapshot {
        source == .appleMusic ? appleMusic : spotify
    }

    private func setSnapshot(_ snapshot: PlayerSnapshot, for source: MusicSource) {
        if source == .appleMusic {
            appleMusic = snapshot
        } else {
            spotify = snapshot
        }
    }

    private func execute(_ source: String, player: MusicSource) -> NSAppleEventDescriptor? {
        guard let script = NSAppleScript(source: source) else { return nil }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            NSLog("%@ AppleScript failed: %@", player.rawValue, error)
            return nil
        }
        return result
    }
}

private struct PlayerSnapshot {
    var state = MusicPlaybackState.stopped
    var title = ""
    var artist = ""
    var artworkURL: URL?
}

private protocol MusicPlayer {
    var source: MusicSource { get }
    var applicationID: String { get }
    var trackScript: String { get }
    var resultCount: Int { get }
    var artworkIndex: Int? { get }
}

private extension MusicPlayer {
    var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: applicationID).isEmpty
    }

    func snapshot(from result: NSAppleEventDescriptor) -> PlayerSnapshot? {
        guard result.numberOfItems == resultCount else { return nil }
        return PlayerSnapshot(
            state: MusicPlaybackState(playerValue: result.atIndex(1)?.stringValue ?? ""),
            title: result.atIndex(2)?.stringValue ?? "",
            artist: result.atIndex(3)?.stringValue ?? "",
            artworkURL: artworkIndex.flatMap { result.atIndex($0)?.stringValue }.flatMap(URL.init(string:))
        )
    }

    func commandScript(_ command: String) -> String {
        "tell application id \"\(applicationID)\" to \(command)"
    }
}

private struct SpotifyPlayer: MusicPlayer {
    let source = MusicSource.spotify
    let applicationID = "com.spotify.client"
    let resultCount = 4
    let artworkIndex: Int? = 4
    let trackScript = """
        tell application id "com.spotify.client"
            set playbackState to player state as text
            if playbackState is "stopped" then return {playbackState, "", "", ""}
            set currentTrack to current track
            return {playbackState, name of currentTrack, artist of currentTrack, artwork url of currentTrack}
        end tell
        """
}

private struct AppleMusicPlayer: MusicPlayer {
    let source = MusicSource.appleMusic
    let applicationID = "com.apple.Music"
    let resultCount = 3
    let artworkIndex: Int? = nil
    let trackScript = """
        tell application id "com.apple.Music"
            set playbackState to player state as text
            if playbackState is "stopped" then return {playbackState, "", ""}
            set currentTrack to current track
            return {playbackState, name of currentTrack, artist of currentTrack}
        end tell
        """
}

private extension Notification.Name {
    static let spotifyPlaybackStateChanged = Notification.Name("com.spotify.client.PlaybackStateChanged")
    static let appleMusicPlayerInfo = Notification.Name("com.apple.Music.playerInfo")
}
