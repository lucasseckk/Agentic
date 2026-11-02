import AgenticCore
import SwiftUI

/// One waiting request as specified in docs/design.md (Anfrage-Karte).
struct RequestCard: View {
    let request: PermissionRequest
    /// True while this card shows the reason text field.
    @Binding var isEditingReason: Bool
    let onDecision: (PermissionDecision) -> Void

    @State private var reason = ""
    @FocusState private var reasonFieldFocused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            statusRing
            VStack(alignment: .leading, spacing: 4) {
                header
                if request.isQuestion {
                    options
                }
                secondaryActions
                if isEditingReason {
                    reasonField
                }
            }
            Spacer(minLength: 8)
            if !request.isQuestion {
                HStack(spacing: 8) {
                    Button("Nein") { onDecision(.deny) }
                        .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.fill))
                    Button("Ja") { onDecision(.allow) }
                        .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.accent))
                }
            }
        }
    }

    private var statusRing: some View {
        Circle()
            .fill(Theme.Colors.fill)
            .frame(width: 44, height: 44)
            .overlay(EscalatingFigure(agent: request.session.agent, since: request.date, pixelSize: 2.4))
    }

    @ViewBuilder
    private var header: some View {
        if request.isQuestion {
            Text("\(request.projectName) · \(request.title)")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(request.detail ?? request.title)
                .font(Theme.Fonts.title)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(2)
        } else {
            Text("\(request.projectName) möchte \(request.title) verwenden")
                .font(Theme.Fonts.title)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
            if let detail = request.detail {
                Text(detail)
                    .font(Theme.Fonts.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
        }
    }

    private var options: some View {
        HStack(spacing: 6) {
            ForEach(Array(request.options.enumerated()), id: \.offset) { index, option in
                Button(option) { onDecision(.choose(index)) }
                    .buttonStyle(CapsuleButtonStyle(background: index == 0 ? Theme.Colors.accent : Theme.Colors.fill))
            }
        }
        .padding(.top, 2)
    }

    private var secondaryActions: some View {
        HStack(spacing: 6) {
            if request.isQuestion {
                TextActionButton("Ablehnen") { onDecision(.deny) }
            } else if let scope = request.alwaysAllowScope {
                TextActionButton("Immer erlauben: \(scope)") { onDecision(.allowAlways) }
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(scope)
            }
            if request.isQuestion || request.alwaysAllowScope != nil {
                Text("·").foregroundStyle(Theme.Colors.textTertiary)
            }
            TextActionButton("Begründung …") { isEditingReason.toggle() }
            Spacer(minLength: 8)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(Duration.seconds(request.remainingTime(timeout: AgenticDefaults.requestTimeout, now: context.date)),
                     format: .time(pattern: .minuteSecond))
                    .monospacedDigit()
            }
            .font(Theme.Fonts.body)
            .foregroundStyle(Theme.Colors.textTertiary)
        }
        .font(Theme.Fonts.body)
    }

    private var reasonField: some View {
        HStack(spacing: 8) {
            TextField("Begründung an den Agent", text: $reason)
                .textFieldStyle(.plain)
                .font(Theme.Fonts.body)
                .padding(.horizontal, Theme.Metrics.capsulePadding)
                .frame(height: Theme.Metrics.capsuleHeight)
                .background(Theme.Colors.fill, in: .capsule)
                .focused($reasonFieldFocused)
                .onSubmit(sendReason)
            Button("Senden", action: sendReason)
                .buttonStyle(CapsuleButtonStyle(background: Theme.Colors.accent))
                .disabled(reason.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.top, 4)
        .onAppear { reasonFieldFocused = true }
        .onExitCommand { isEditingReason = false }
    }

    private func sendReason() {
        let text = reason.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        onDecision(.denyWithReason(text))
    }
}

/// Filled capsule button from the design spec.
struct CapsuleButtonStyle: ButtonStyle {
    let background: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Fonts.title)
            .foregroundStyle(Theme.Colors.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, Theme.Metrics.capsulePadding)
            .frame(height: Theme.Metrics.capsuleHeight)
            .background(background, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.capsule)
    }
}

/// Small secondary action shown as plain text.
private struct TextActionButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .foregroundStyle(Theme.Colors.textSecondary)
    }
}
