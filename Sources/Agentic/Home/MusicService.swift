import AgenticCore
import AppKit
import Foundation
import Observation

/// Reads and controls Spotify without launching it.
@MainActor
@Observable
final class MusicService: NSObject {
    private(set) var title = ""
    private(set) var artist = ""
    private(set) var artworkURL: URL?
    private(set) var playbackState = MusicPlaybackState.stopped

    var isPlaying: Bool { playbackState.isPlaying }
    var hasTrack: Bool { !title.isEmpty }

    override init() {
        super.init()
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(reloadFromNotification),
            name: .spotifyPlaybackStateChanged,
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

    /// Any defaults write lands here; only a new music source needs the AppleScript round trip.
    @ObservationIgnored private var loadedSource: String?

    @objc nonisolated private func sourceMayHaveChanged() {
        Task { @MainActor [weak self] in
            guard let self, UserDefaults.standard.string(forKey: MusicSource.defaultsKey) != self.loadedSource else { return }
            self.reload()
        }
    }

    @objc nonisolated private func reloadFromNotification() {
        Task { @MainActor [weak self] in self?.reload() }
    }

    private func reload() {
        loadedSource = UserDefaults.standard.string(forKey: MusicSource.defaultsKey)
        guard showsSpotify, isSpotifyRunning else {
            clear()
            return
        }
        guard let result = execute(Self.trackScript), result.numberOfItems == 4 else {
            clear()
            return
        }
        playbackState = MusicPlaybackState(playerValue: result.atIndex(1)?.stringValue ?? "")
        title = result.atIndex(2)?.stringValue ?? ""
        artist = result.atIndex(3)?.stringValue ?? ""
        artworkURL = result.atIndex(4)?.stringValue.flatMap(URL.init(string:))
    }

    private func run(_ command: String) {
        guard showsSpotify, isSpotifyRunning else { return }
        _ = execute("tell application id \"com.spotify.client\" to \(command)")
    }

    private var showsSpotify: Bool {
        let value = UserDefaults.standard.string(forKey: MusicSource.defaultsKey)
        return MusicSource(rawValue: value ?? "") != .appleMusic
    }

    private var isSpotifyRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty
    }

    private func execute(_ source: String) -> NSAppleEventDescriptor? {
        guard let script = NSAppleScript(source: source) else { return nil }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            NSLog("Spotify AppleScript failed: %@", error)
            return nil
        }
        return result
    }

    private func clear() {
        title = ""
        artist = ""
        artworkURL = nil
        playbackState = .stopped
    }

    private static let trackScript = """
        tell application id "com.spotify.client"
            set playbackState to player state as text
            if playbackState is "stopped" then return {playbackState, "", "", ""}
            set currentTrack to current track
            return {playbackState, name of currentTrack, artist of currentTrack, artwork url of currentTrack}
        end tell
        """
}

private extension Notification.Name {
    static let spotifyPlaybackStateChanged = Notification.Name("com.spotify.client.PlaybackStateChanged")
}
