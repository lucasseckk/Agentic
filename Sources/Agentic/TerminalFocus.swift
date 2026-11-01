import AgenticCore
import AppKit

/// Brings the Apple Terminal window of a session to the front.
@MainActor
enum TerminalFocus {
    static func focus(_ session: SessionInfo) {
        if let tty = session.tty, focusTab(tty: tty) {
            return
        }
        // Without a known tab at least show the terminal.
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Terminal").first?.activate()
    }

    /// Selects the tab with `tty` and raises its window; false if no tab matched.
    private static func focusTab(tty: String) -> Bool {
        let escaped = tty.replacingOccurrences(of: "\"", with: "")
        let source = """
            tell application "Terminal"
                repeat with w in windows
                    repeat with t in tabs of w
                        if tty of t is "\(escaped)" then
                            set selected of t to true
                            set index of w to 1
                            activate
                            return true
                        end if
                    end repeat
                end repeat
            end tell
            return false
            """
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            NSLog("Agentic: Terminal focus failed: \(error)")
        }
        return result?.booleanValue == true
    }
}
