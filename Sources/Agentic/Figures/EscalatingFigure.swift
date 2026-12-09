import AgenticCore
import SwiftUI

/// The waiting agent's figure, escalating with the time a request has waited.
/// Claude and Codex get pixel figures, other agents a pulsing exclamation mark.
struct EscalatingFigure: View {
    let agent: String
    /// When the request was opened.
    let since: Date
    var pixelSize: CGFloat = 1.75

    var body: some View {
        let agentColor = CustomAgent.saved.first { $0.id == agent }?.swiftUIColor
        // Runs only while a request is open; the slide-out and the pulse need the full 30 fps.
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let elapsed = context.date.timeIntervalSince(since)
            let timeout = AgenticDefaults.requestTimeout
            let stage = EscalationStage(elapsed: elapsed, timeout: timeout)
            let leaving = EscalationStage.leavingProgress(elapsed: elapsed, timeout: timeout)
            Group {
                if let figure = PixelFigure.forAgent(agent) {
                    pixelFigure(figure, stage: stage, time: context.date.timeIntervalSinceReferenceDate)
                } else {
                    ExclamationMark(
                        stage: stage, time: context.date.timeIntervalSinceReferenceDate,
                        agentColor: agentColor
                    )
                }
            }
            .offset(x: leaving * 24)
            .opacity(1 - leaving)
        }
        .frame(width: CGFloat(PixelFigure.width) * pixelSize, height: CGFloat(PixelFigure.height) * pixelSize + 4)
        .accessibilityLabel("\(IslandTab.displayName(ofAgent: agent)) wartet auf eine Antwort")
    }

    private func pixelFigure(_ figure: PixelFigure, stage: EscalationStage, time: TimeInterval) -> some View {
        let stepDuration: TimeInterval = switch stage {
        case .happy: 0.16
        case .impatient: 0.3
        case .angry: 0.11
        case .leaving: 0.14
        }
        let step = Int(time / stepDuration)
        return PixelCanvas(
            pixels: figure.frame(stage: stage, step: step), colors: figure.colors(for: stage), pixelSize: pixelSize
        )
        .offset(x: stage == .angry ? (step % 2 == 0 ? -0.75 : 0.75) : 0, y: jumpOffset(stage: stage, step: step))
    }

    /// Happy figures hop: stand, crouch, up, up.
    private func jumpOffset(stage: EscalationStage, step: Int) -> CGFloat {
        guard stage == .happy else { return 0 }
        return [0, pixelSize, -3 * pixelSize, -2 * pixelSize][step % 4]
    }
}

/// Draws one frame of a `PixelFigure`.
struct PixelCanvas: View {
    let pixels: [[Character]]
    let colors: [Character: Color]
    let pixelSize: CGFloat

    var body: some View {
        Canvas { context, _ in
            for (y, row) in pixels.enumerated() {
                for (x, pixel) in row.enumerated() {
                    guard let color = colors[pixel] else { continue }
                    let rect = CGRect(x: CGFloat(x) * pixelSize, y: CGFloat(y) * pixelSize, width: pixelSize, height: pixelSize)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .frame(width: CGFloat(PixelFigure.width) * pixelSize, height: CGFloat(PixelFigure.height) * pixelSize)
    }
}

/// Fallback for custom agents: an exclamation mark in the agent's colour that pulses
/// faster and turns redder.
private struct ExclamationMark: View {
    let stage: EscalationStage
    let time: TimeInterval
    let agentColor: Color?

    var body: some View {
        let period: TimeInterval = switch stage {
        case .happy: 1.2
        case .impatient: 0.8
        case .angry, .leaving: 0.4
        }
        let pulse = 0.5 + 0.5 * sin(time / period * 2 * .pi)
        Text("!")
            .font(.system(size: 15, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .scaleEffect(1 + 0.15 * pulse)
            .opacity(0.6 + 0.4 * pulse)
    }

    private var color: Color {
        switch stage {
        case .happy: agentColor ?? Theme.Colors.statusYellow
        case .impatient: Color(red: 1, green: 0.6, blue: 0.2)
        case .angry, .leaving: Theme.Colors.statusRed
        }
    }
}
