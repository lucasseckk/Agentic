import AgenticCore
import AppKit

/// Connected screens as `DisplayChoice` sees them, and the screen the island uses.
@MainActor
enum Screens {
    static var choice: DisplayChoice {
        DisplayChoice(rawValue: UserDefaults.standard.string(forKey: DisplayChoice.defaultsKey))
    }

    /// The screen for the island according to the settings.
    static func islandScreen() -> NSScreen? {
        let screens = NSScreen.screens
        let infos = screens.map { DisplayChoice.Screen(id: id(of: $0) ?? "", isBuiltIn: isBuiltIn($0)) }
        let activeID = choice == .activeWindow ? activeWindowScreen().flatMap(id(of:)) : nil
        return choice.screenIndex(in: infos, activeScreenID: activeID).map { screens[$0] }
    }

    /// Stable across reconnects and restarts, unlike the display number.
    static func id(of screen: NSScreen) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID(of: screen))?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    static func isBuiltIn(_ screen: NSScreen) -> Bool {
        CGDisplayIsBuiltin(displayID(of: screen)) != 0
    }

    private static func displayID(of screen: NSScreen) -> CGDirectDisplayID {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }

    /// The screen showing the frontmost app's frontmost window. Window bounds need no
    /// screen recording permission.
    private static func activeWindowScreen() -> NSScreen? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let window = windows.first(where: {
                  $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
              }),
              let boundsInfo = window[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsInfo),
              let primaryHeight = NSScreen.screens.first?.frame.maxY
        else { return nil }
        // Window bounds count from the top of the primary screen, AppKit from its bottom.
        let center = CGPoint(x: bounds.midX, y: primaryHeight - bounds.midY)
        return NSScreen.screens.first { $0.frame.contains(center) }
    }
}
