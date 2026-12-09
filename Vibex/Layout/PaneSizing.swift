import AppKit

/// How readily a pane gives up or takes width when the window (or a neighbour) changes size.
/// Slack goes to the most elastic panes first, the way NSSplitView's holding priorities hand it
/// out, so a live window resize and the solver agree and nothing flickers.
nonisolated enum PaneElasticity: Int, Comparable, Sendable {
    /// Keeps its width; it moves last (a simulator showing a device at its natural size).
    case fixed
    /// Gives and takes after the primary pane (a browser, a diff, a file).
    case flexible
    /// Takes the slack first (the terminal).
    case primary

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The split item's holding priority: lower gives way first.
    var holdingPriority: NSLayoutConstraint.Priority {
        switch self {
        case .primary: NSLayoutConstraint.Priority(250)
        case .flexible: NSLayoutConstraint.Priority(270)
        case .fixed: NSLayoutConstraint.Priority(490)
        }
    }
}

/// What a pane declares about its width. The split controller lays panes out from these alone.
nonisolated struct PaneSizing: Equatable, Sendable {
    /// The pane's kind ("terminal", "editor", "simulator"): what a dragged width is remembered under.
    var id: String
    var minimum: CGFloat
    /// The width the content looks right at (the simulator: its device, framed, at full height).
    /// nil when any width is as good as another.
    var ideal: CGFloat?
    var maximum: CGFloat?
    /// Used by Build mode when there's no ideal: as narrow as the content is still useful.
    var compact: CGFloat?
    var elasticity: PaneElasticity
    /// What the pane is showing, when a dragged width only makes sense for that content: another
    /// device or a rotation gets its own remembered width, or its ideal.
    var content: String?

    init(id: String, minimum: CGFloat, ideal: CGFloat? = nil, maximum: CGFloat? = nil, compact: CGFloat? = nil, elasticity: PaneElasticity, content: String? = nil) {
        self.id = id
        self.minimum = minimum
        self.ideal = ideal.map { max($0, minimum) }
        self.maximum = maximum.map { max($0, minimum) }
        self.compact = compact
        self.elasticity = elasticity
        self.content = content
    }

    /// Key for the remembered width.
    var memoryKey: String { content.map { "\(id).\($0)" } ?? id }

    func clamp(_ width: CGFloat) -> CGFloat {
        min(max(width, minimum), maximum ?? .greatestFiniteMagnitude)
    }
}

/// A view controller that sits in the workspace split and says how wide it wants to be.
protocol SizedPane: AnyObject {
    var sizing: PaneSizing { get }
    /// Called when `sizing` changed (another tab, another device, a new window height).
    var onSizingChange: () -> Void { get set }
}

/// Pure layout math for the workspace split, free of AppKit views so it is unit-testable.
nonisolated enum PaneLayout {
    /// How close (in points) a drag has to come to a pane's ideal width to snap onto it.
    static let snapDistance: CGFloat = 12
    /// Watch mode gives the non-primary panes this share of the width, but at least `watchMinimum`.
    static let watchShare: CGFloat = 0.58
    static let watchMinimum: CGFloat = 880

    /// The width each pane starts from before slack is shared out, for a layout mode.
    /// - Parameter remembered: widths the user dragged to, by `PaneSizing.memoryKey`.
    static func preferred(_ panes: [PaneSizing], mode: LayoutMode, available: CGFloat, remembered: [String: CGFloat]) -> [CGFloat?] {
        let top = panes.map(\.elasticity).max()
        let others = panes.filter { $0.elasticity != top }.count
        return panes.map { pane in
            switch mode {
            case .balanced:
                return remembered[pane.memoryKey] ?? pane.ideal
            case .build:
                return pane.elasticity == top ? nil : (pane.ideal ?? pane.compact ?? pane.minimum)
            case .watch:
                guard pane.elasticity != top, others > 0 else { return nil }
                return max(watchMinimum, available * watchShare) / CGFloat(others)
            }
        }
    }

    /// Widths for `panes` that add up to `available` (whole points). Each pane starts at its
    /// preferred width (or an even share of what's left), clamped to its range; the difference is
    /// then taken from or given to the most elastic panes first. Only a window narrower than the
    /// minimums together squeezes panes below their minimum.
    static func solve(_ panes: [PaneSizing], preferred: [CGFloat?], available: CGFloat) -> [CGFloat] {
        guard !panes.isEmpty else { return [] }
        let available = max(available, 0)
        var widths = [CGFloat](repeating: 0, count: panes.count)
        var open: [Int] = []
        for i in panes.indices {
            if let width = preferred.indices.contains(i) ? preferred[i] : nil {
                widths[i] = panes[i].clamp(width)
            } else {
                open.append(i)
            }
        }
        if !open.isEmpty {
            let share = max(available - widths.reduce(0, +), 0) / CGFloat(open.count)
            for i in open { widths[i] = panes[i].clamp(share) }
        }

        // Share the difference out, most elastic first, within each pane's range.
        let tiers = Set(panes.map(\.elasticity)).sorted(by: >)
        for tier in tiers {
            distribute(&widths, panes: panes, members: panes.indices.filter { panes[$0].elasticity == tier }, available: available, bounded: true)
        }
        // Nobody could take it within their range: the most elastic pane goes past its maximum,
        // or every pane goes below its minimum.
        let delta = available - widths.reduce(0, +)
        if delta > 0.5, let top = tiers.first {
            distribute(&widths, panes: panes, members: panes.indices.filter { panes[$0].elasticity == top }, available: available, bounded: false)
        } else if delta < -0.5 {
            let total = widths.reduce(0, +)
            if total > 0 { widths = widths.map { $0 * available / total } }
        }
        return rounded(widths, panes: panes, available: available)
    }

    /// Water-fills the gap between `available` and the current total across `members`.
    private static func distribute(_ widths: inout [CGFloat], panes: [PaneSizing], members: [Int], available: CGFloat, bounded: Bool) {
        var active = members
        for _ in 0..<(members.count + 1) {
            let delta = available - widths.reduce(0, +)
            guard abs(delta) > 0.01, !active.isEmpty else { return }
            let step = delta / CGFloat(active.count)
            var stillActive: [Int] = []
            for i in active {
                let proposed = widths[i] + step
                let limited = bounded ? panes[i].clamp(proposed) : max(proposed, 0)
                widths[i] = limited
                if abs(limited - proposed) < 0.01 { stillActive.append(i) }
            }
            active = stillActive
        }
    }

    /// Whole points that still add up: the remainder goes to the most elastic pane.
    private static func rounded(_ widths: [CGFloat], panes: [PaneSizing], available: CGFloat) -> [CGFloat] {
        var result = widths.map { $0.rounded() }
        let target = available.rounded()
        let rest = target - result.reduce(0, +)
        if rest != 0, let absorber = panes.indices.max(by: { panes[$0].elasticity < panes[$1].elasticity }) {
            result[absorber] = max(result[absorber] + rest, 0)
        }
        return result
    }

    /// A dragged width pulled onto the pane's ideal when it comes within `snapDistance` of it.
    static func snap(_ width: CGFloat, to ideal: CGFloat?, distance: CGFloat = snapDistance) -> CGFloat {
        guard let ideal, abs(width - ideal) <= distance else { return width }
        return ideal
    }

    /// Where divider `index` sits for these widths, in the split view's coordinates.
    static func dividerPosition(_ index: Int, widths: [CGFloat], dividerThickness: CGFloat) -> CGFloat {
        widths.prefix(index + 1).reduce(0, +) + CGFloat(index) * dividerThickness
    }

    /// What to remember after the user placed the panes: a pane left at its ideal follows the ideal
    /// (so a taller window still fits the device), anything else keeps the width it was given.
    static func remember(_ widths: [CGFloat], panes: [PaneSizing], into memory: inout [String: CGFloat]) {
        for (pane, width) in zip(panes, widths) {
            if let ideal = pane.ideal, abs(width - ideal) < 1 {
                memory[pane.memoryKey] = nil
            } else {
                memory[pane.memoryKey] = width
            }
        }
    }

    /// One keyboard step of the divider between `index` and `index + 1`: `step` points, stopping
    /// at either pane's ideal width on the way, and inside both panes' ranges.
    static func nudge(_ widths: [CGFloat], panes: [PaneSizing], divider index: Int, by step: CGFloat) -> [CGFloat] {
        guard index >= 0, index + 1 < widths.count else { return widths }
        let pair = widths[index] + widths[index + 1]
        var left = widths[index] + step
        // Stop at an ideal crossed on the way (either side's), so the natural size is one key away.
        var stops: [CGFloat] = []
        if let ideal = panes[index].ideal { stops.append(ideal) }
        if let ideal = panes[index + 1].ideal { stops.append(pair - ideal) }
        for stop in stops where abs(stop - widths[index]) > 0.5 {
            let crossed = step > 0 ? (stop > widths[index] && stop < left) : (stop < widths[index] && stop > left)
            if crossed { left = stop }
        }
        let low = max(panes[index].minimum, pair - (panes[index + 1].maximum ?? .greatestFiniteMagnitude))
        let high = min(panes[index].maximum ?? .greatestFiniteMagnitude, pair - panes[index + 1].minimum)
        left = low <= high ? min(max(left, low), high) : widths[index]
        var result = widths
        result[index] = left.rounded()
        result[index + 1] = pair - result[index]
        return result
    }
}
