import AppKit
import os

/// Which columns are showing, for the activity bar.
@Observable
final class PaneVisibility {
    var terminal = true
    var editor = true
}

/// The workspace split: the terminal and the tabbed editor area (browser tabs, simulator, diff…).
///
/// It knows nothing about what a pane shows. Every column is a `SizedPane` that declares its
/// minimum, ideal and maximum width and how elastic it is; `PaneLayout` turns those, the layout
/// mode and the widths the user dragged to into divider positions. A column whose last tab closed
/// goes away, and comes back from the activity bar.
final class WorkspaceSplitViewController: NSSplitViewController, NSMenuItemValidation {
    let session: ProjectSession
    let terminalPane: TerminalPaneViewController
    let editor: EditorAreaViewController
    var simulatorPane: SimulatorPaneViewController { editor.simulatorPane }
    var browserPane: BrowserPaneViewController { editor.browserPane }
    let panes = PaneVisibility()

    private(set) var mode: LayoutMode = .balanced
    /// Widths the user dragged panes to, by `PaneSizing.memoryKey`; saved with the project.
    private var remembered: [String: CGFloat]
    private var isSwapped: Bool
    /// The column shown alone, the others collapsed (⇧⌘↩).
    private weak var maximized: NSViewController?
    private var isSettingPosition = false
    private var draggingDivider: Int?
    /// The pane a drag is snapped onto (its ideal width), for one haptic tick per snap.
    private var snappedPane: Int?
    private var lastLayoutWidth: CGFloat = 0
    private var hasAppliedInitialLayout = false
    private var isLayoutScheduled = false
    /// Where the running spring is headed, so a keyboard step during it continues from there.
    private var animationTarget: [CGFloat]?
    private lazy var animator = SpringAnimator(view: splitView)

    private struct Column {
        let item: NSSplitViewItem
        let pane: any SizedPane
        var controller: NSViewController { item.viewController }
    }

    private var terminalColumn: Column!
    private var editorColumn: Column!

    /// Keyboard steps move a divider this far, stopping at an ideal width on the way.
    static let nudgeStep: CGFloat = 40

    init(session: ProjectSession, sourceControl: SourceControlModel, skills: SkillsModel) {
        self.session = session
        terminalPane = TerminalPaneViewController(session: session)
        editor = EditorAreaViewController(session: session, sourceControl: sourceControl, skills: skills)
        remembered = session.state.rememberedPaneWidths
        isSwapped = session.state.panesSwapped == true
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        let split = WorkspaceSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.onDoubleClickDivider = { [weak self] index in self?.resetDivider(index) }
        split.onDragBegan = { [weak self] index in self?.dragBegan(index) }
        split.onDragEnded = { [weak self] _ in self?.dragEnded() }
        splitView = split
        super.loadView()
        view.frame = NSRect(x: 0, y: 0, width: 1600, height: 1000)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        terminalColumn = Column(item: NSSplitViewItem(viewController: terminalPane), pane: terminalPane)
        editorColumn = Column(item: NSSplitViewItem(viewController: editor), pane: editor)
        for column in orderedColumns {
            applyPolicy(to: column)
            addSplitViewItem(column.item)
        }

        animator.onFrame = { [weak self] positions in self?.setPositions(positions) }
        animator.onSettle = { [weak self] in self?.animationTarget = nil }

        for column in orderedColumns {
            column.pane.onSizingChange = { [weak self] in self?.paneSizingChanged() }
        }
        simulatorPane.runInTerminal = { [weak self] command in
            guard let self else { return }
            terminalPane.runCommandInNewTab(command)
            view.window?.makeKeyAndOrderFront(nil)
        }
        terminalPane.emptyActions = PaneEmptyActions(
            terminal: { [weak self] in self?.focusTerminal(nil) },
            simulator: { [weak self] in self?.focusSimulator(nil) },
            browser: { [weak self] in self?.focusBrowser(nil) }
        )
        terminalPane.onTabsChange = { [weak self] in self?.updatePanes() }
        editor.onTabsChange = { [weak self] in self?.updatePanes() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard !hasAppliedInitialLayout else { return }
        hasAppliedInitialLayout = true
        mode = session.state.layout
        DispatchQueue.main.async { [weak self] in self?.layoutPanes(animated: false) }
    }

    // MARK: - Columns

    /// Every column, in the order they sit on screen.
    private var orderedColumns: [Column] { isSwapped ? [editorColumn, terminalColumn] : [terminalColumn, editorColumn] }

    private func isShowing(_ column: Column) -> Bool { splitViewItems.contains(column.item) }

    /// The columns taking up width, left to right.
    private var visibleColumns: [Column] {
        orderedColumns.filter { isShowing($0) && !$0.item.isCollapsed }
    }

    /// While a column is maximized, every other column is collapsed.
    private func shouldCollapse(_ column: Column) -> Bool {
        maximized != nil && column.controller !== maximized
    }

    /// A pane's declared range and elasticity become its split item's constraints, so AppKit's own
    /// live resizing already hands slack out the way the solver does.
    private func applyPolicy(to column: Column) {
        let sizing = column.pane.sizing
        let item = column.item
        if item.minimumThickness != sizing.minimum { item.minimumThickness = sizing.minimum }
        let maximum = sizing.maximum ?? NSSplitViewItem.unspecifiedDimension
        if item.maximumThickness != maximum { item.maximumThickness = maximum }
        if item.holdingPriority != sizing.elasticity.holdingPriority { item.holdingPriority = sizing.elasticity.holdingPriority }
    }

    // MARK: - Closing and reopening columns

    /// A column with no tabs closes. When both are empty the terminal column stays, showing a
    /// "Nothing open" state, so the window is never blank. Closing removes the column's split item
    /// (it has nothing left to keep alive). Columns come and go with a short crossfade, already at
    /// their final widths, so nothing jumps.
    private func updatePanes() {
        guard isViewLoaded, terminalColumn != nil else { return }
        let editorEmpty = editor.tabs.isEmpty
        let terminalEmpty = terminalPane.isEmpty && terminalPane.hasLoadedTabs
        let showTerminal = !terminalEmpty || editorEmpty
        let showEditor = !editorEmpty
        let wanted = orderedColumns.filter { $0.controller === terminalPane ? showTerminal : showEditor }
        // A maximized column that closed gives the window back to the others.
        if let maximized, !wanted.contains(where: { $0.controller === maximized }) || wanted.count < 2 {
            self.maximized = nil
        }
        let current = splitViewItems
        let needsChange = wanted.map(\.item) != current || orderedColumns.contains { $0.item.isCollapsed != shouldCollapse($0) }
        guard needsChange else {
            syncPanes()
            return
        }
        let hadEditor = isShowing(editorColumn), hadTerminal = isShowing(terminalColumn)
        crossfade {
            animator.cancel()
            animationTarget = nil
            for column in orderedColumns where column.item.isCollapsed != shouldCollapse(column) {
                column.item.isCollapsed = shouldCollapse(column)
            }
            for item in current where !wanted.contains(where: { $0.item === item }) { removeSplitViewItem(item) }
            for (index, column) in wanted.enumerated() where !isShowing(column) {
                applyPolicy(to: column)
                insertSplitViewItem(column.item, at: min(index, splitViewItems.count))
            }
            view.layoutSubtreeIfNeeded()
            layoutPanes(animated: false)
        }
        syncPanes()
        // Keystrokes follow whichever column is still showing.
        if hadEditor, !showEditor { terminalPane.focusCurrentTerminal() } else if hadTerminal, !showTerminal { editor.focusSelected() }
        // The split view may settle its items on the next pass; place the dividers again after it.
        DispatchQueue.main.async { [weak self] in
            guard let self, !animator.isAnimating, draggingDivider == nil else { return }
            layoutPanes(animated: false)
        }
    }

    func updatePanesAfterTabChange() { updatePanes() }

    private func syncPanes() {
        let terminal = isShowing(terminalColumn) && !terminalPane.isEmpty
        let editor = isShowing(editorColumn)
        if panes.terminal != terminal { panes.terminal = terminal }
        if panes.editor != editor { panes.editor = editor }
    }

    /// A short fade over a change of which columns show. With Reduce Motion it is the gentler
    /// equivalent of a slide, so it stays.
    private func crossfade(_ change: () -> Void) {
        guard hasAppliedInitialLayout, view.window != nil else { return change() }
        splitView.wantsLayer = true
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.18
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        splitView.layer?.add(fade, forKey: "panes")
        change()
    }

    // MARK: - Laying out

    private var available: CGFloat {
        splitView.bounds.width - splitView.dividerThickness * CGFloat(max(visibleColumns.count - 1, 0))
    }

    private var currentWidths: [CGFloat] { visibleColumns.map { $0.controller.view.frame.width } }

    /// Where the panes should be for the current mode, window width and remembered widths.
    private func solvedWidths() -> [CGFloat] {
        let sizings = visibleColumns.map(\.pane.sizing)
        let preferred = PaneLayout.preferred(sizings, mode: mode, available: available, remembered: remembered)
        return PaneLayout.solve(sizings, preferred: preferred, available: available)
    }

    private var shouldAnimate: Bool {
        hasAppliedInitialLayout && view.window != nil && !view.inLiveResize && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Puts every divider where the solver says, with a spring unless Reduce Motion is on or the
    /// window is being resized live.
    private func layoutPanes(animated: Bool) {
        visibleColumns.forEach(applyPolicy)
        guard visibleColumns.count > 1, available > 0 else { return }
        move(to: solvedWidths(), animated: animated)
    }

    private func move(to widths: [CGFloat], animated: Bool) {
        let target = positions(for: widths)
        let current = positions(for: currentWidths)
        guard zip(target, current).contains(where: { abs($0 - $1) > 0.5 }) || animator.isAnimating else { return }
        if animated, shouldAnimate {
            animationTarget = widths
            animator.animate(from: current, to: target)
        } else {
            animator.cancel()
            animationTarget = nil
            setPositions(target)
        }
    }

    private func positions(for widths: [CGFloat]) -> [Double] {
        guard widths.count > 1 else { return [] }
        return (0..<(widths.count - 1)).map { Double(PaneLayout.dividerPosition($0, widths: widths, dividerThickness: splitView.dividerThickness)) }
    }

    private func setPositions(_ positions: [Double]) {
        isSettingPosition = true
        for (index, position) in positions.enumerated() where index < splitView.arrangedSubviews.count - 1 {
            splitView.setPosition(CGFloat(position), ofDividerAt: index)
        }
        isSettingPosition = false
    }

    /// A pane's sizing changed: another tab, another device, a rotation, a new window height.
    private func paneSizingChanged() {
        guard hasAppliedInitialLayout, draggingDivider == nil else { return }
        visibleColumns.forEach(applyPolicy)
        // Sizing is reported from inside layout passes; positioning there gets overridden.
        guard !isLayoutScheduled else { return }
        isLayoutScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isLayoutScheduled = false
            guard draggingDivider == nil else { return }
            layoutPanes(animated: true)
        }
    }

    // MARK: - Modes

    @objc func toggleBuildMode(_ sender: Any?) {
        apply(mode: mode == .build ? .balanced : .build, animated: true, revealing: true)
    }

    @objc func toggleWatchMode(_ sender: Any?) {
        apply(mode: mode == .watch ? .balanced : .watch, animated: true, revealing: true)
    }

    @objc func balancedMode(_ sender: Any?) {
        apply(mode: .balanced, animated: true)
    }

    /// `revealing` brings the mode's own pane forward: the browser for Watch, the simulator for Build.
    /// Only a deliberate switch does that. Restoring a layout, reopening a column, or making room for
    /// a tab only sets the widths, so whatever was just opened stays in front.
    func apply(mode newMode: LayoutMode, animated: Bool, revealing: Bool = false) {
        mode = newMode
        session.update { $0.layout = newMode }
        Log.layout.info("layout mode → \(newMode.rawValue, privacy: .public)")
        // Watch is for the browser (Netflix); Build is for the app being built.
        if revealing {
            switch newMode {
            case .watch: editor.showBrowser()
            case .build: if editor.isSimulatorOpen { editor.select(.simulator) }
            case .balanced: break
            }
        }
        if maximized != nil {
            maximized = nil
            updatePanes()
        }
        layoutPanes(animated: animated)
    }

    // MARK: - Resizing

    /// When the window (or the sidebar) changes the width, solve again: fixed panes (a simulator)
    /// keep their width and the terminal takes the slack. The split items' holding priorities
    /// already do this during a live resize, so the correction is usually nothing.
    override func viewDidLayout() {
        super.viewDidLayout()
        let width = splitView.bounds.width
        defer { lastLayoutWidth = width }
        guard hasAppliedInitialLayout, lastLayoutWidth > 0, abs(width - lastLayoutWidth) > 0.5, !animator.isAnimating, draggingDivider == nil else { return }
        // Positioning inside the split view's own layout pass gets overridden; do it right after.
        DispatchQueue.main.async { [weak self] in
            guard let self, !animator.isAnimating, draggingDivider == nil else { return }
            layoutPanes(animated: false)
        }
    }

    // MARK: - Dragging dividers

    private func dragBegan(_ index: Int) {
        animator.cancel()
        animationTarget = nil
        draggingDivider = index
        snappedPane = nil
    }

    /// A drag is the user choosing widths: remember them (once, when the drag ends) and stay in
    /// Balanced, so the next window resize or relaunch keeps them.
    private func dragEnded() {
        guard draggingDivider != nil else { return }
        draggingDivider = nil
        snappedPane = nil
        rememberCurrentWidths()
    }

    private func rememberCurrentWidths(_ widths: [CGFloat]? = nil) {
        let columns = visibleColumns
        guard columns.count > 1 else { return }
        let widths = widths ?? currentWidths
        guard widths.count == columns.count, widths.allSatisfy({ $0 > 0 }) else { return }
        PaneLayout.remember(widths, panes: columns.map(\.pane.sizing), into: &remembered)
        let mode = LayoutMode.balanced
        if self.mode != mode { self.mode = mode }
        session.update {
            $0.rememberedPaneWidths = remembered
            $0.layout = mode
        }
    }

    /// While dragging, a pane that comes near its ideal width snaps onto it (the simulator lands on
    /// exactly its device's width), with an alignment tick from the trackpad.
    /// NSSplitViewController doesn't implement this itself (calling super throws), so no super call.
    override func splitView(_ splitView: NSSplitView, constrainSplitPosition proposedPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        guard draggingDivider != nil, !isSettingPosition else { return proposedPosition }
        let views = splitView.arrangedSubviews
        let columns = visibleColumns
        guard dividerIndex + 1 < views.count, views.count == columns.count else { return proposedPosition }
        let start = views[dividerIndex].frame.minX
        let end = views[dividerIndex + 1].frame.maxX
        let left = columns[dividerIndex].pane.sizing, right = columns[dividerIndex + 1].pane.sizing
        var position = proposedPosition
        var snapped: Int?
        let leftWidth = proposedPosition - start
        let rightWidth = end - proposedPosition - splitView.dividerThickness
        if let ideal = left.ideal, PaneLayout.snap(leftWidth, to: ideal) == ideal {
            position = start + ideal
            snapped = dividerIndex
        } else if let ideal = right.ideal, PaneLayout.snap(rightWidth, to: ideal) == ideal {
            position = end - splitView.dividerThickness - ideal
            snapped = dividerIndex + 1
        }
        if let snapped, snapped != snappedPane {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        snappedPane = snapped
        return position
    }

    /// A wider grab area than the 1pt hairline.
    override func splitView(_ splitView: NSSplitView, effectiveRect proposedEffectiveRect: NSRect, forDrawnRect drawnRect: NSRect, ofDividerAt dividerIndex: Int) -> NSRect {
        let rect = super.splitView(splitView, effectiveRect: proposedEffectiveRect, forDrawnRect: drawnRect, ofDividerAt: dividerIndex)
        return rect.union(drawnRect.insetBy(dx: -WorkspaceSplitView.grabMargin, dy: 0))
    }

    /// Double-clicking a divider forgets the widths dragged on either side of it: a pane with an
    /// ideal width (the simulator) goes back to exactly that, the others share what's left.
    private func resetDivider(_ index: Int) {
        let columns = visibleColumns
        guard index + 1 < columns.count else { return }
        for column in columns[index...(index + 1)] {
            remembered[column.pane.sizing.memoryKey] = nil
        }
        mode = .balanced
        session.update {
            $0.rememberedPaneWidths = remembered
            $0.layout = .balanced
        }
        layoutPanes(animated: true)
    }

    // MARK: - Pane commands

    /// The column holding keyboard focus, or the editor area.
    private var focusedColumn: Column? {
        let columns = visibleColumns
        if let responder = view.window?.firstResponder as? NSView,
           let column = columns.first(where: { responder.isDescendant(of: $0.controller.view) }) {
            return column
        }
        return columns.first { $0.controller === editor } ?? columns.first
    }

    /// ⇧⌘↩: the focused column takes the whole window; again brings the others back where they were.
    @objc func toggleMaximizePane(_ sender: Any?) {
        if maximized != nil {
            restorePanes()
        } else if visibleColumns.count > 1, let column = focusedColumn {
            maximize(column.controller)
        }
    }

    /// Shows only the column with `controller`, the others collapsed (still alive).
    private func maximize(_ controller: NSViewController) {
        guard visibleColumns.count > 1 else { return }
        animator.cancel()
        animationTarget = nil
        maximized = controller
        setCollapsed(animated: true)
    }

    /// Brings the collapsed columns back; the solver puts them where the mode and the remembered
    /// widths say, as before.
    func restorePanes() {
        guard maximized != nil else { return }
        maximized = nil
        setCollapsed(animated: true)
    }

    private func setCollapsed(animated: Bool) {
        let columns = orderedColumns.filter(isShowing)
        let animate = animated && shouldAnimate
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animate ? 0.25 : 0
            context.allowsImplicitAnimation = animate
            for column in columns where column.item.isCollapsed != shouldCollapse(column) {
                if animate {
                    column.item.animator().isCollapsed = shouldCollapse(column)
                } else {
                    column.item.isCollapsed = shouldCollapse(column)
                }
            }
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.maximized == nil else { return }
                self.syncPanes()
                self.layoutPanes(animated: true)
            }
        }
        if maximized != nil, let column = orderedColumns.first(where: { $0.controller === maximized }) {
            if column.controller === editor { editor.focusSelected() } else { terminalPane.focusCurrentTerminal() }
        }
        if !animate, maximized == nil { layoutPanes(animated: false) }
    }

    /// Shows `controller`'s column if another column is maximized.
    private func reveal(_ controller: NSViewController) {
        if let maximized, maximized !== controller { restorePanes() }
    }

    /// Puts the editor area on the other side of the terminal.
    @objc func swapPanes(_ sender: Any?) {
        guard visibleColumns.count > 1, maximized == nil else { return }
        isSwapped.toggle()
        session.update { $0.panesSwapped = isSwapped }
        crossfade {
            animator.cancel()
            animationTarget = nil
            // Moving the first item to the end is the swap for two columns, and keeps the other's view in place.
            if let first = splitViewItems.first {
                removeSplitViewItem(first)
                let wanted = orderedColumns.filter { $0.item === first || isShowing($0) }
                insertSplitViewItem(first, at: wanted.firstIndex { $0.item === first } ?? splitViewItems.count)
            }
            view.layoutSubtreeIfNeeded()
            layoutPanes(animated: false)
        }
    }

    @objc func moveDividerLeft(_ sender: Any?) { nudge(by: -Self.nudgeStep) }
    @objc func moveDividerRight(_ sender: Any?) { nudge(by: Self.nudgeStep) }

    /// Moves the divider beside the focused column one step, stopping at an ideal width on the way.
    private func nudge(by step: CGFloat) {
        let columns = visibleColumns
        guard columns.count > 1, let focused = focusedColumn,
              let index = columns.firstIndex(where: { $0.item === focused.item }) else { return }
        let divider = min(index, columns.count - 2)
        let from = animationTarget ?? currentWidths
        let widths = PaneLayout.nudge(from, panes: columns.map(\.pane.sizing), divider: divider, by: step)
        guard widths != from else { NSSound.beep(); return }
        rememberCurrentWidths(widths)
        move(to: widths, animated: true)
    }

    /// Forgets every dragged width: each pane back to its ideal, or an even share.
    @objc func resetPaneSizes(_ sender: Any?) {
        for column in visibleColumns { remembered[column.pane.sizing.memoryKey] = nil }
        if maximized != nil { restorePanes() }
        apply(mode: .balanced, animated: true)
        session.update { $0.rememberedPaneWidths = remembered }
    }

    /// What the MCP layout tool reports: each showing pane and its width, left to right.
    var layoutSummary: String {
        let columns = visibleColumns
        let parts = zip(columns, currentWidths).map { "\($0.0.pane.sizing.id) \(Int($0.1))pt" }
        var text = "Layout: \(mode.rawValue)"
        if maximized != nil { text += ", maximized" }
        return text + ". " + parts.joined(separator: " | ") + "."
    }

    /// For the MCP tool: maximize the column showing `pane` ("terminal" or "editor").
    func maximize(pane: String) -> Bool {
        let controller: NSViewController = pane == "terminal" ? terminalPane : editor
        guard visibleColumns.contains(where: { $0.controller === controller }) else { return false }
        if maximized === controller { return true }
        if maximized != nil { restorePanes() }
        maximize(controller)
        return true
    }

    // MARK: - Focus

    @objc func focusTerminal(_ sender: Any?) {
        view.window?.makeKeyAndOrderFront(nil)
        reveal(terminalPane)
        // Opens a shell when every tab was closed; the column expands through onTabsChange.
        terminalPane.reopen()
    }

    /// Shows one terminal tab, reopening the terminal column if it was closed.
    func showTerminalTab(_ id: UUID) {
        guard terminalPane.hasTab(id) else { return }
        reveal(terminalPane)
        terminalPane.selectTab(id)
        updatePanes()
        terminalPane.focusCurrentTerminal()
    }

    @objc func focusSimulator(_ sender: Any?) {
        view.window?.makeKeyAndOrderFront(nil)
        reveal(editor)
        editor.openSimulator(select: true)
        simulatorPane.focus()
    }

    @objc func focusBrowser(_ sender: Any?) {
        view.window?.makeKeyAndOrderFront(nil)
        reveal(editor)
        editor.showBrowser()
        // A freshly opened tab joins the window on the next pass.
        DispatchQueue.main.async { [weak self] in self?.browserPane.focusWebView() }
    }

    func windowDidBecomeKey() {
        if view.window?.firstResponder === view.window {
            terminalPane.focusCurrentTerminal()
        }
    }

    func prepareForTermination() {
        terminalPane.persistTabs()
        editor.prepareForTermination()
        session.saveNow()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let canArrange = visibleColumns.count > 1
        switch menuItem.action {
        case #selector(toggleBuildMode(_:)):
            menuItem.state = mode == .build ? .on : .off
        case #selector(toggleWatchMode(_:)):
            menuItem.state = mode == .watch ? .on : .off
        case #selector(balancedMode(_:)):
            menuItem.state = mode == .balanced ? .on : .off
        case #selector(toggleMaximizePane(_:)):
            menuItem.title = maximized != nil ? String(localized: "Restore Panes") : String(localized: "Maximize Pane")
            return maximized != nil || canArrange
        case #selector(swapPanes(_:)), #selector(moveDividerLeft(_:)), #selector(moveDividerRight(_:)), #selector(resetPaneSizes(_:)):
            return canArrange
        default:
            break
        }
        return true
    }
}
