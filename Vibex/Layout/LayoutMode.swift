import Foundation

enum LayoutMode: String, CaseIterable, Sendable {
    /// Every pane at the width the user dragged it to, or its ideal width.
    case balanced
    /// The primary pane (the terminal) wide; the others only as wide as their content needs: the
    /// simulator's device, or a mini player.
    case build
    /// The editor area (Netflix, a design) wide, the terminal narrow.
    case watch
}

/// The two columns' widths as versions before 2.12 saved them; read once to seed the remembered
/// pane widths.
nonisolated struct ColumnWidths: Equatable, Sendable {
    var terminal: CGFloat
    var editor: CGFloat

    var total: CGFloat { terminal + editor }
}
