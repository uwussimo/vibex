import AppKit

/// Thin hairline dividers that read correctly next to the terminal, the transparent slot and the
/// video, with a wider grab area than the hairline, double-click to reset, and a callback when a
/// drag ends (so the controller remembers the result once, not on every mouse move).
final class WorkspaceSplitView: NSSplitView {
    /// Points either side of the hairline that still grab the divider.
    static let grabMargin: CGFloat = 4

    var onDoubleClickDivider: (Int) -> Void = { _ in }
    var onDragBegan: (Int) -> Void = { _ in }
    var onDragEnded: (Int) -> Void = { _ in }
    private var mouseUpMonitor: Any?

    override var dividerThickness: CGFloat { 1 }
    override var dividerColor: NSColor { NSColor.separatorColor.withAlphaComponent(0.6) }

    /// The divider under `point` (in this view's coordinates), counting the grab margin.
    func dividerIndex(at point: NSPoint) -> Int? {
        let views = arrangedSubviews
        guard views.count > 1, bounds.contains(point) else { return nil }
        for index in 0..<(views.count - 1) where !views[index].isHidden && !views[index + 1].isHidden {
            let edge = views[index].frame.maxX
            let grab = NSRect(x: edge - Self.grabMargin, y: bounds.minY, width: dividerThickness + 2 * Self.grabMargin, height: bounds.height)
            if grab.contains(point) { return index }
        }
        return nil
    }

    /// The margin beside the hairline belongs to the divider, not to the pane under it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if !isHidden, let superview, dividerIndex(at: convert(point, from: superview)) != nil { return self }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        guard let index = dividerIndex(at: convert(event.locationInWindow, from: nil)) else {
            super.mouseDown(with: event)
            return
        }
        if event.clickCount == 2 {
            onDoubleClickDivider(index)
            return
        }
        onDragBegan(index)
        // NSSplitView tracks the drag in its own loop and returns on mouse-up.
        super.mouseDown(with: event)
        if NSEvent.pressedMouseButtons & 1 == 0 {
            onDragEnded(index)
        } else {
            waitForMouseUp(index)
        }
    }

    /// In case the drag outlives mouseDown: finish on the real mouse-up.
    private func waitForMouseUp(_ index: Int) {
        if let mouseUpMonitor { NSEvent.removeMonitor(mouseUpMonitor) }
        mouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, let monitor = self.mouseUpMonitor else { return }
                NSEvent.removeMonitor(monitor)
                self.mouseUpMonitor = nil
                DispatchQueue.main.async { self.onDragEnded(index) }
            }
            return event
        }
    }
}
