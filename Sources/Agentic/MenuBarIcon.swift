import AppKit

/// The menu bar icon: the Claude-style pixel figure as a single-color template image,
/// eyes cut out, so the menu bar tints it for light and dark mode.
enum MenuBarIcon {
    /// Size of one figure pixel in points; 3 device pixels on Retina screens.
    private static let pixelSize: CGFloat = 1.5

    static let image: NSImage = {
        let rows = PixelFigure.claude.frame(stage: .happy, step: 0)
            .filter { $0.contains("o") }
        let size = NSSize(width: CGFloat(PixelFigure.width) * pixelSize, height: CGFloat(rows.count) * pixelSize)
        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.setFill()
            for (y, row) in rows.enumerated() {
                for (x, pixel) in row.enumerated() where pixel == "o" {
                    NSRect(x: CGFloat(x) * pixelSize, y: CGFloat(y) * pixelSize, width: pixelSize, height: pixelSize).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Agentic"
        return image
    }()
}
