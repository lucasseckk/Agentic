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

struct DisplayChoiceTests {
    let screens = [
        DisplayChoice.Screen(id: "EXT-1", isBuiltIn: false),
        DisplayChoice.Screen(id: "MAC", isBuiltIn: true),
        DisplayChoice.Screen(id: "EXT-2", isBuiltIn: false),
    ]

    @Test func rawValuesRoundTrip() {
        for choice in [DisplayChoice.builtIn, .activeWindow, .display(id: "ABC-123")] {
            #expect(DisplayChoice(rawValue: choice.rawValue) == choice)
        }
        #expect(DisplayChoice(rawValue: nil) == .builtIn)
        #expect(DisplayChoice(rawValue: "unsinn") == .builtIn)
    }

    @Test func picksTheChosenScreen() {
        #expect(DisplayChoice.builtIn.screenIndex(in: screens, activeScreenID: "EXT-2") == 1)
        #expect(DisplayChoice.display(id: "EXT-2").screenIndex(in: screens, activeScreenID: nil) == 2)
        #expect(DisplayChoice.activeWindow.screenIndex(in: screens, activeScreenID: "EXT-1") == 0)
    }

    @Test func fallsBackToBuiltInDisplay() {
        #expect(DisplayChoice.display(id: "WEG").screenIndex(in: screens, activeScreenID: nil) == 1)
        #expect(DisplayChoice.activeWindow.screenIndex(in: screens, activeScreenID: nil) == 1)
        // Lid closed: no built-in display, the first screen is used.
        #expect(DisplayChoice.builtIn.screenIndex(in: [screens[0], screens[2]], activeScreenID: nil) == 0)
        #expect(DisplayChoice.builtIn.screenIndex(in: [], activeScreenID: nil) == nil)
    }
}

struct HookMaintenanceRuleTests {
    let current = "/Users/me/Developer/Agentic/build/Agentic.app/Contents/MacOS/agentic-bridge"

    @Test func readsInstalledBridgePath() throws {
        let path = "/Users/me/It's here/agentic-bridge"
        let settings = try HookInstaller.install(into: nil, bridgePath: path, dialect: .claude)
        #expect(HookInstaller.installedBridgePath(in: settings, dialect: .claude) == path)
        #expect(HookInstaller.installedBridgePath(in: settings, dialect: .codex) == nil)
        #expect(HookInstaller.installedBridgePath(in: nil, dialect: .claude) == nil)
    }

    @Test func updatesOutdatedHooksOfThisBridge() throws {
        let settings = try HookInstaller.install(into: nil, bridgePath: current, dialect: .claude)
        let old = Data(String(decoding: settings, as: UTF8.self).replacingOccurrences(of: "620", with: "200").utf8)
        #expect(HookInstaller.needsAutomaticUpdate(in: old, bridgePath: current, dialect: .claude) { _ in true })
        #expect(!HookInstaller.needsAutomaticUpdate(in: settings, bridgePath: current, dialect: .claude) { _ in true })
    }

    @Test func takesOverHooksOfAMovedApp() throws {
        let settings = try HookInstaller.install(into: nil, bridgePath: "/old/agentic-bridge", dialect: .codex)
        #expect(HookInstaller.needsAutomaticUpdate(in: settings, bridgePath: current, dialect: .codex) { _ in false })
    }

    @Test func leavesHooksOfAnotherExistingBuildAlone() throws {
        let settings = try HookInstaller.install(into: nil, bridgePath: "/other/build/agentic-bridge", dialect: .claude)
        #expect(!HookInstaller.needsAutomaticUpdate(in: settings, bridgePath: current, dialect: .claude) { _ in true })
    }

    @Test func neverInstallsHooksOnItsOwn() {
        #expect(!HookInstaller.needsAutomaticUpdate(in: nil, bridgePath: current, dialect: .claude) { _ in true })
    }
}
