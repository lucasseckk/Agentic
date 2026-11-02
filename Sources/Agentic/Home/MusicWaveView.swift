import AppKit
import SwiftUI

/// Animated bars shown beside the collapsed island while music plays. Each bar swings
/// at its own calm pace, roughly once per second. The bars are Core Animation layers, so
/// the window server animates them and the app does not wake up for every frame (#86).
struct MusicWaveView: NSViewRepresentable {
    /// Angular speed per bar in radians per second (one swing every 1–1.4 s).
    private static let speeds: [Double] = [5.2, 6.3, 4.6, 5.8, 4.9]
    private static let barWidth: CGFloat = 2
    private static let spacing: CGFloat = 2
    private static let minHeight: CGFloat = 4
    private static let maxHeight: CGFloat = 14

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        for (index, speed) in Self.speeds.enumerated() {
            let bar = CALayer()
            bar.backgroundColor = NSColor(Theme.Colors.textPrimary).cgColor
            bar.cornerRadius = 1
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: Self.maxHeight)
            bar.position = CGPoint(
                x: CGFloat(index) * (Self.barWidth + Self.spacing) + Self.barWidth / 2, y: Self.maxHeight / 2
            )
            // Half a sine period from low to high and back, like the former sin(t * speed).
            let swing = CABasicAnimation(keyPath: "transform.scale.y")
            swing.fromValue = Self.minHeight / Self.maxHeight
            swing.toValue = 1
            swing.duration = .pi / speed
            swing.autoreverses = true
            swing.repeatCount = .infinity
            swing.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            swing.timeOffset = Double(index) * 1.3 / speed
            bar.add(swing, forKey: "swing")
            view.layer?.addSublayer(bar)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        CGSize(
            width: CGFloat(Self.speeds.count) * Self.barWidth + CGFloat(Self.speeds.count - 1) * Self.spacing,
            height: Self.maxHeight
        )
    }
}
