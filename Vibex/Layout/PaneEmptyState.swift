import SwiftUI

struct PaneEmptyActions {
    var terminal: () -> Void
    var simulator: () -> Void
    var browser: () -> Void
}

/// Shown when every terminal and editor tab is closed, so the window never goes blank: the three
/// panes, each with the shortcut that brings it back.
struct PaneEmptyState: View {
    let actions: PaneEmptyActions

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("Nothing open")
                    .font(.vibex(size: 17, weight: .semibold))
                Text("Open a terminal to start, or bring back the simulator or browser.")
                    .font(.vibex(size: 12.5))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 8) {
                EmptyStateRow(icon: .terminal, title: String(localized: "New Terminal"), shortcut: "⌘1", isPrimary: true, action: actions.terminal)
                EmptyStateRow(icon: .phone, title: String(localized: "Simulator"), shortcut: "⌘2", action: actions.simulator)
                EmptyStateRow(icon: .globe, title: String(localized: "Browser"), shortcut: "⌘3", action: actions.browser)
            }
            .frame(width: 260)
        }
        .foregroundStyle(Theme.text)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}

private struct EmptyStateRow: View {
    let icon: Icon
    let title: String
    let shortcut: String
    var isPrimary = false
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconView(icon, size: 15)
                    .frame(width: 18)
                Text(title)
                    .font(.vibex(size: 13, weight: .medium))
                Spacer()
                Text(shortcut)
                    .font(.vibex(size: 12))
                    .foregroundStyle(isPrimary ? Theme.onAccent.opacity(0.7) : Theme.faint)
            }
            .foregroundStyle(isPrimary ? Theme.onAccent : Theme.text)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .fill(isPrimary ? Theme.accent : (isHovering ? Theme.raised : Theme.card))
            )
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(isPrimary ? Color.clear : Theme.line))
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .onHover { isHovering = $0 }
    }
}
