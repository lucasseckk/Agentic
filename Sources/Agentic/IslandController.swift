import AgenticCore
import AppKit
import SwiftUI

/// Places the island panel at the notch and opens it while the cursor hovers over it.
@MainActor
final class IslandController {
    private let model: IslandModel
    private let panel: NotchPanel
    private var hotKeys: HotKeys?
    private var mouseMonitor: Any?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var brightnessMonitor: BrightnessMonitor?
    /// `AGENTIC_PIN_OPEN=1` keeps the island expanded, e.g. for screenshots and UI checks;
    /// `AGENTIC_TAB=agent1|agent2|home` picks the tab.
    private let isPinnedOpen = ProcessInfo.processInfo.environment["AGENTIC_PIN_OPEN"] == "1"

    init(hub: AgentHub) {
        model = IslandModel(hub: hub, layout: Self.currentLayout(earWidth: IslandAppearance.Style.classic.earWidth))

        let hostingView = IslandHostingView(rootView: IslandView(model: model))
        hostingView.sizingOptions = []
        // As the window's content view, NSHostingView shrinks the panel to the collapsed
        // island on the first layout despite empty sizingOptions; inside a plain container
        // it only follows the panel, whose size `positionPanel` alone decides.
        let container = NSView()
        hostingView.autoresizingMask = [.width, .height]
        container.addSubview(hostingView)
        panel = NotchPanel(contentView: container)
        hostingView.onMouseMoved = { [weak self] in self?.updateHover() }

        positionPanel()
        panel.orderFrontRegardless()

        hotKeys = HotKeys { [weak self] answer in self?.model.hub.answerOldest(answer) }
        model.onKeyboardFocusChange = { [weak self] wantsKeyboard in self?.setKeyboardFocus(wantsKeyboard) }
        observeRequests()
        brightnessMonitor = BrightnessMonitor { [weak self] _ in self?.updateLayout() }
        updateLayout()
        if isPinnedOpen {
            model.isExpanded = true
            panel.ignoresMouseEvents = false
            if let tab = ProcessInfo.processInfo.environment["AGENTIC_TAB"].flatMap(IslandTab.init(rawValue:)) {
                model.selectedTab = tab
            }
        }

        // While the panel ignores the mouse, movement is delivered to other apps.
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateHover() }
        }
        // Screens plugged in or out, the screen choice changed, or, when following the
        // active window, another app or space came to the front.
        let workspace = NSWorkspace.shared.notificationCenter
        for (center, name) in [
            (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification),
            (NotificationCenter.default, UserDefaults.didChangeNotification),
            (workspace, NSWorkspace.didActivateApplicationNotification),
            (workspace, NSWorkspace.activeSpaceDidChangeNotification),
        ] {
            let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateLayout() }
            }
            observers.append((center, observer))
        }
    }

    private func updateLayout() {
        let appearance = IslandAppearance(rawValue: UserDefaults.standard.string(forKey: IslandAppearance.defaultsKey) ?? "") ?? .standard
        brightnessMonitor?.isRunning = appearance == .adaptive
        var layout = Self.currentLayout(earWidth: IslandAppearance.Style.classic.earWidth)
        // Only the notch blends into the backlit menu bar; the floating pill keeps its look.
        let style = layout.isFloating ? .classic : appearance.style(brightness: brightnessMonitor?.brightness)
        if style.earWidth != layout.earWidth {
            layout = Self.currentLayout(earWidth: style.earWidth)
        }
        if style != model.islandStyle {
            withAnimation(Theme.Animations.standard) { model.islandStyle = style }
        }
        guard layout != model.layout else { return }
        model.layout = layout
        positionPanel()
    }

    private func positionPanel() {
        panel.setFrame(model.layout.panelFrame, display: true)
    }

    private func updateHover() {
        // Typing a reason keeps the island open even if the cursor wanders off.
        guard !isPinnedOpen, model.editingReasonFor == nil else { return }
        let isInside = model.layout.isHovering(
            NSEvent.mouseLocation, isExpanded: model.isExpanded, showsSides: model.showsSides, showsMenu: model.showsMenu
        )
        panel.ignoresMouseEvents = !isInside
        // The request menu takes clicks but stays small; it opens the island on request.
        if model.showsMenu { return }
        guard model.isExpanded != isInside else { return }
        // Opening with waiting requests shows the tab of the oldest one.
        if isInside, let oldest = model.hub.pendingRequests.first {
            model.selectedTab = IslandTab.tab(forAgent: oldest.session.agent)
        }
        model.isExpanded = isInside
        if isInside {
            model.hub.acknowledgeTimeouts()
            model.calendarService.reload()
        }
    }

    /// Keeps the collapsed indicator, the shortcuts and an open reason field in sync
    /// with the waiting requests.
    private func observeRequests() {
        let requests = withObservationTracking {
            model.hub.pendingRequests
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeRequests() }
        }
        hotKeys?.isEnabled = !requests.isEmpty
        // The menu appears or goes away under a resting cursor.
        updateHover()
        if let editing = model.editingReasonFor, !requests.contains(where: { $0.id == editing }) {
            model.editingReasonFor = nil
        }
    }

    /// The panel takes the keyboard only for the reason field and gives it back afterwards.
    private func setKeyboardFocus(_ wantsKeyboard: Bool) {
        panel.acceptsKeyboard = wantsKeyboard
        if wantsKeyboard {
            panel.makeKey()
        } else {
            panel.resignKey()
            NSWorkspace.shared.frontmostApplication?.activate()
            updateHover()
        }
    }

    /// The screen chosen in the settings; without a notch the island floats below the menu bar.
    private static func currentLayout(earWidth: CGFloat) -> IslandLayout {
        guard let screen = Screens.islandScreen() ?? NSScreen.main else {
            return IslandLayout(screenFrame: .zero, auxiliaryTopLeftArea: nil, auxiliaryTopRightArea: nil, earWidth: earWidth)
        }
        return IslandLayout(
            screenFrame: screen.frame,
            auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea.map { screenRect($0, in: screen) },
            auxiliaryTopRightArea: screen.auxiliaryTopRightArea.map { screenRect($0, in: screen) },
            menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY,
            earWidth: earWidth
        )
    }

    /// The auxiliary areas are relative to the screen; the layout works in global coordinates.
    private static func screenRect(_ rect: CGRect, in screen: NSScreen) -> CGRect {
        rect.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY)
    }
}
