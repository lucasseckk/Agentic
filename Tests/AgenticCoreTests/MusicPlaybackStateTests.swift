import Testing
@testable import AgenticCore

struct MusicPlaybackStateTests {
    @Test func mapsPlayerValues() {
        #expect(MusicPlaybackState(playerValue: "playing").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "paused").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "stopped").isPlaying)
        #expect(!MusicPlaybackState(playerValue: "unknown").isPlaying)
    }
}
