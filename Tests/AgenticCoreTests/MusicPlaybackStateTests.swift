import Testing
@testable import AgenticCore

struct MusicPlaybackStateTests {
    @Test func mapsPlayerValues() {
        #expect(MusicPlaybackState(playerValue: "playing").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "paused").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "stopped").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "unknown").isPlaying)
    }

    @Test func explicitPreferenceAlwaysWins() {
        #expect(selected(.spotify, spotify: .stopped, appleMusic: .playing) == .spotify)
        #expect(selected(.appleMusic, spotify: .playing, appleMusic: .stopped) == .appleMusic)
    }

    @Test func automaticUsesTheOnlyPlayingSource() {
        #expect(selected(.automatic, spotify: .playing, appleMusic: .paused) == .spotify)
        #expect(selected(.automatic, spotify: .paused, appleMusic: .playing) == .appleMusic)
    }

    @Test func automaticUsesTheLastSourceWhenBothPlay() {
        #expect(selected(.automatic, spotify: .playing, appleMusic: .playing, lastStarted: .appleMusic) == .appleMusic)
        #expect(selected(.automatic, spotify: .playing, appleMusic: .playing, lastStarted: .spotify) == .spotify)
    }

    @Test func automaticKeepsThePausedSource() {
        #expect(selected(.automatic, spotify: .stopped, appleMusic: .paused) == .appleMusic)
        #expect(selected(.automatic, spotify: .paused, appleMusic: .paused, lastStarted: .appleMusic) == .appleMusic)
    }

    private func selected(
        _ preference: MusicSource,
        spotify: MusicPlaybackState,
        appleMusic: MusicPlaybackState,
        lastStarted: MusicSource? = nil
    ) -> MusicSource {
        MusicSource.selectedPlayer(
            preference: preference,
            spotifyState: spotify,
            appleMusicState: appleMusic,
            lastStarted: lastStarted
        )
    }
}
