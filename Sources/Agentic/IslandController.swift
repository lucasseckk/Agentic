import AgenticCore
import AppKit
import SwiftUI

/// Places the island panel at the notch and opens it while the cursor hovers over it.
@MainActor
final class IslandController {
    private let model: IslandModel
    private let panel: NotchPanel
    private var mouseMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    init() {
        model = IslandModel(layout: Self.currentLayout())

        let hostingView = IslandHostingView(rootView: IslandView(model: model))
        hostingView.sizingOptions = []
        panel = NotchPanel(contentView: hostingView)
        hostingView.onMouseMoved = { [weak self] in self?.updateHover() }

        positionPanel()
        panel.orderFrontRegardless()

        // While the panel ignores the mouse, movement is delivered to other apps.
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateHover() }
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.model.layout = Self.currentLayout()
                self.positionPanel()
            }
        }
    }

    private func positionPanel() {
        panel.setFrame(model.layout.panelFrame, display: true)
    }

    private func updateHover() {
        let isInside = model.layout.hoverRect(isExpanded: model.isExpanded, showsSides: model.showsSides).contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !isInside
        if model.isExpanded != isInside {
            model.isExpanded = isInside
        }
    }

    /// For now only the built-in display, the one with a notch (screen selection: issue #1).
    private static func currentLayout() -> IslandLayout {
        let screen = NSScreen.screens.first { $0.auxiliaryTopLeftArea != nil }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        return IslandLayout(
            screenFrame: screen.frame,
            auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea.map { screenRect($0, in: screen) },
            auxiliaryTopRightArea: screen.auxiliaryTopRightArea.map { screenRect($0, in: screen) }
        )
    }

    /// The auxiliary areas are relative to the screen; the layout works in global coordinates.
    private static func screenRect(_ rect: CGRect, in screen: NSScreen) -> CGRect {
        rect.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY)
    }
}
