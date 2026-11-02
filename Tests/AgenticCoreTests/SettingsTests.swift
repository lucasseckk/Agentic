import Foundation
import Testing
@testable import AgenticCore

struct SettingsTests {
    @Test func hotKeyRoundTripsThroughDefaults() throws {
        let combo = HotKeyCombo(keyCode: 16, modifiers: HotKeyCombo.defaultModifiers)
        #expect(HotKeyCombo(rawValue: combo.rawValue) == combo)
        #expect(HotKeyCombo(rawValue: "kaputt") == nil)
        #expect(HotKeyCombo(rawValue: "1 2 3") == nil)
    }

    @Test func hotKeySymbolsFollowMenuOrder() {
        let all = HotKeyCombo.Modifier.self
        let combo = HotKeyCombo(keyCode: 0, modifiers: all.command | all.shift | all.option | all.control)
        #expect(combo.modifierSymbols == "⌃⌥⇧⌘")
        #expect(HotKeyCombo(keyCode: 0, modifiers: HotKeyCombo.defaultModifiers).modifierSymbols == "⌥⌘")
    }

    @Test func hotKeyNeedsCommandOptionOrControl() {
        #expect(!HotKeyCombo(keyCode: 0, modifiers: 0).isValid)
        #expect(!HotKeyCombo(keyCode: 0, modifiers: HotKeyCombo.Modifier.shift).isValid)
        #expect(HotKeyCombo(keyCode: 0, modifiers: HotKeyCombo.Modifier.control).isValid)
    }

    @Test func defaultsKeysAreStable() {
        #expect(HotKeyCombo.defaultsKey(for: .yes) == "hotkey.yes")
        #expect(HotKeyCombo.defaultsKey(for: .always) == "hotkey.always")
        #expect(MusicSource.defaultsKey == "music.source")
        #expect(MusicSource(rawValue: "appleMusic") == .appleMusic)
    }

    @Test func hookTimeoutCoversLongestRequestTimeout() throws {
        let settings = try HookInstaller.install(into: nil, bridgePath: "/x/agentic-bridge", dialect: .claude)
        let hooks = try #require((try JSONSerialization.jsonObject(with: settings) as? [String: Any])?["hooks"] as? [String: Any])
        let group = try #require((hooks["PermissionRequest"] as? [[String: Any]])?.first)
        let timeout = try #require((group["hooks"] as? [[String: Any]])?.first?["timeout"] as? Int)
        #expect(Double(timeout) > AgenticDefaults.requestTimeoutRange.upperBound)
        #expect(!HookInstaller.needsUpdate(in: settings, bridgePath: "/x/agentic-bridge", dialect: .claude))
    }

    @Test func olderInstallationNeedsUpdate() throws {
        let settings = try HookInstaller.install(into: nil, bridgePath: "/x/agentic-bridge", dialect: .codex)
        let old = String(decoding: settings, as: UTF8.self).replacingOccurrences(of: "620", with: "200")
        #expect(HookInstaller.needsUpdate(in: Data(old.utf8), bridgePath: "/x/agentic-bridge", dialect: .codex))
        #expect(HookInstaller.needsUpdate(in: settings, bridgePath: "/y/agentic-bridge", dialect: .codex))
        #expect(!HookInstaller.needsUpdate(in: nil, bridgePath: "/x/agentic-bridge", dialect: .codex))
    }
}
