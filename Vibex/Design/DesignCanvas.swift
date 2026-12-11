import AppKit
import Observation
import QuartzCore
import SwiftUI

/// A view of the board: how much it's scaled, and where its top-left corner sits in the canvas.
nonisolated struct DesignCamera: Equatable, Sendable {
    var zoom: Double
    var offset: CGSize

    /// Takes what was drawn for this camera to where `live` would draw it. It's only a scale and a
    /// move, so the GPU applies it to what's already drawn, without SwiftUI doing anything.
    func transform(to live: DesignCamera) -> CGAffineTransform {
        let scale = live.zoom / zoom
        return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: live.offset.width - offset.width * scale, ty: live.offset.height - offset.height * scale)
    }

    /// The part of the board in view, in board points.
    func visibleRect(in viewport: CGSize) -> CGRect {
        CGRect(x: -offset.width / zoom, y: -offset.height / zoom, width: viewport.width / zoom, height: viewport.height / zoom)
    }
}

/// Where the canvas is looking.
///
/// Two cameras: `zoom` and `offset` follow every trackpad event, and `rendered` is where the
/// board's views were last drawn. Between the two, the drawn board is moved and scaled as a
/// picture; when the gesture rests, `settle()` draws it again where it now is, sharp.
@Observable
final class DesignCanvasModel {
    static let zoomRange: ClosedRange<Double> = 0.05...4

    private(set) var zoom = 0.5
    private(set) var offset = CGSize(width: 60, height: 80)
    /// What the board's views are drawn for. Only the board reads it, so it's redrawn when a
    /// gesture settles and never during one.
    private(set) var rendered = DesignCamera(zoom: 0.5, offset: CGSize(width: 60, height: 80))
    /// Screens far out of view, drawn as plain cards until the canvas comes near them.
    private(set) var culled: Set<String> = []
    var viewport = CGSize.zero
    var contentSize = CGSize.zero
    /// Width taken by the panels floating over each side, so fitting keeps everything in the clear.
    var leadingInset = 0.0
    var trailingInset = 0.0
    /// True once the user has moved around, so new screens stop re-framing the view.
    private(set) var hasMoved = false
    /// Each screen's place on the board, in board points, as it was last laid out.
    @ObservationIgnored var screenFrames: [String: CGRect] = [:]
    /// Set by the canvas view, which turns a move into a layer transform. Without one, moves settle at once.
    @ObservationIgnored var onMove: ((_ animated: Bool) -> Void)?

    var camera: DesignCamera { DesignCamera(zoom: zoom, offset: offset) }

    func pan(by delta: CGSize) {
        offset.width += delta.width
        offset.height += delta.height
        hasMoved = true
        moved()
    }

    /// Keeps the point under `anchor` where it is, as maps and Figma do.
    func zoom(by factor: Double, around anchor: CGPoint, animated: Bool = false) {
        zoom(to: zoom * factor, around: anchor, animated: animated)
    }

    func zoom(to scale: Double, around anchor: CGPoint, animated: Bool = false) {
        // NaN-proof: a NaN zoom would reach the dot grid's Int(_:) and CALayer frames, both of which trap.
        let new = scale.clamped(to: Self.zoomRange)
        let applied = new / zoom
        offset.width = anchor.x - (anchor.x - offset.width) * applied
        offset.height = anchor.y - (anchor.y - offset.height) * applied
        zoom = new
        hasMoved = true
        moved(animated: animated)
    }

    func zoomFromCenter(by factor: Double) {
        zoom(by: factor, around: CGPoint(x: viewport.width / 2, y: viewport.height / 2), animated: true)
    }

    /// 100%, keeping `anchor` (the middle, unless given) where it is.
    func actualSize(around anchor: CGPoint? = nil) {
        zoom(to: 1, around: anchor ?? CGPoint(x: viewport.width / 2, y: viewport.height / 2), animated: true)
    }

    /// Shows everything, leaving room for the toolbar and zoom controls.
    func fit(animated: Bool = true) {
        guard contentSize.width > 0, contentSize.height > 0, viewport.width > 0, viewport.height > 0 else { return }
        let margin = 48.0, top = 64.0
        let available = max(viewport.width - leadingInset - trailingInset, 200)
        let scale = min((available - margin * 2) / contentSize.width, (viewport.height - top - margin) / contentSize.height)
        let new = min(max(scale, Self.zoomRange.lowerBound), 1)
        zoom = new
        offset = CGSize(width: leadingInset + max((available - contentSize.width * new) / 2, margin), height: top)
        hasMoved = false
        moved(animated: animated)
    }

    private func moved(animated: Bool = false) {
        if let onMove { onMove(animated) } else { settle() }
    }

    /// Draws the board for where the canvas looks now.
    func settle() {
        if rendered != camera { rendered = camera }
        updateCulling()
    }

    /// How much past the view, as a share of it, stays drawn. Half a view on each side lets a pan
    /// reveal screens that are already there, while drawing again after a pinch stays cheap.
    nonisolated static let cullMargin = 0.5

    /// Screens past the margin cost nothing until the canvas comes near: they're plain cards.
    func updateCulling() {
        guard viewport.width > 0, viewport.height > 0 else { return }
        let visible = camera.visibleRect(in: viewport)
        let near = visible.insetBy(dx: -visible.width * Self.cullMargin, dy: -visible.height * Self.cullMargin)
        let far = Set(screenFrames.filter { !$0.value.intersects(near) }.keys)
        if far != culled { culled = far }
    }
}

private final class DesignFlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// The canvas: dots, and the board over them.
///
/// SwiftUI draws the board once for a settled camera. While the trackpad moves, the drawn board is
/// only scaled and moved as a layer (`sublayerTransform`), which costs the GPU a matrix and SwiftUI
/// nothing, however many screens there are. When the gesture rests, or the picture would run out
/// or blur, SwiftUI draws it again at the new scale, in the same frame the transform goes away.
final class DesignCanvasView: NSView {
    let model: DesignModel
    let board: DesignBoardHostingView
    private let stage = DesignFlippedView()
    private let dots = DesignDotsView()
    private var settleTimer: Timer?
    private var isAnimating = false
    /// Fingers are on the trackpad (or its momentum is running). Until they lift, the board is only
    /// moved and scaled as a picture, since drawing it again mid-pinch is what made zooming stutter.
    var isGesturing = false

    override var isFlipped: Bool { true }

    init(model: DesignModel) {
        self.model = model
        board = DesignBoardHostingView(rootView: DesignCanvasSurface(model: model))
        super.init(frame: .zero)
        wantsLayer = true
        clipsToBounds = true
        board.design = model
        board.canvasView = self
        board.sizingOptions = []
        stage.wantsLayer = true
        addSubview(dots)
        addSubview(stage)
        stage.addSubview(board)
        model.canvas.onMove = { [weak self] animated in self?.cameraMoved(animated: animated) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The transform applied to the drawn board right now.
    var stageTransform: CGAffineTransform {
        stage.layer.map { CATransform3DGetAffineTransform($0.sublayerTransform) } ?? .identity
    }

    override func layout() {
        super.layout()
        dots.frame = bounds
        stage.frame = bounds
        board.frame = stage.bounds
        let canvas = model.canvas
        if canvas.viewport != bounds.size {
            canvas.viewport = bounds.size
            if !canvas.hasMoved { canvas.fit(animated: false) } else { settle(flush: false) }
        }
        dots.update(camera: canvas.camera)
    }

    private func cameraMoved(animated: Bool) {
        let canvas = model.canvas
        settleTimer?.invalidate()
        settleTimer = nil
        if animated, window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            animate(to: canvas.camera)
            return
        }
        if isAnimating {
            stage.layer?.removeAnimation(forKey: "camera")
            isAnimating = false
        }
        let transform = canvas.rendered.transform(to: canvas.camera)
        setStageTransform(transform)
        dots.update(camera: canvas.camera)
        if window == nil || Self.needsRedraw(transform, in: bounds.size, gesturing: isGesturing) {
            settle()
        } else {
            // Redrawing at every step of a gesture is what made it lag: wait until it rests. A
            // trackpad says when it ends; the longer wait is only in case that never arrives.
            settleTimer = Timer.scheduledTimer(withTimeInterval: isGesturing ? 0.6 : 0.12, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.isGesturing = false
                    self?.settle()
                }
            }
        }
    }

    /// Whether the drawn board can no longer stand in: zoomed in so far it would blur, or moved so
    /// far that the part drawn around the view runs out.
    ///
    /// While a pinch is under way it waits for the fingers to lift unless the picture is far gone,
    /// because drawing every screen again at a new scale is the slow part (hundreds of ms).
    nonisolated static func needsRedraw(_ transform: CGAffineTransform, in viewport: CGSize, gesturing: Bool = false) -> Bool {
        guard viewport.width > 0, viewport.height > 0 else { return true }
        let scale = transform.a
        let zoomed = abs(scale - 1) > 0.02
        if gesturing && zoomed { return scale > 8 || scale < 1.0 / 8 }
        if scale > 2.5 || scale < 0.4 { return true }
        // What's in view now, where it was when the board was drawn.
        let seen = CGRect(origin: .zero, size: viewport).applying(transform.inverted())
        let margin = DesignCanvasModel.cullMargin * 0.85
        let drawn = CGRect(origin: .zero, size: viewport).insetBy(dx: -viewport.width * margin, dy: -viewport.height * margin)
        return !drawn.contains(seen)
    }

    /// Draws the board again for the current camera, and drops the transform in the same frame.
    func settle(flush: Bool = true) {
        settleTimer?.invalidate()
        settleTimer = nil
        guard !isAnimating else { return }
        let canvas = model.canvas
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        canvas.settle()
        if flush { board.layoutSubtreeIfNeeded() }
        setStageTransform(.identity)
        CATransaction.commit()
        dots.update(camera: canvas.camera)
    }

    /// Whether the board on screen is a moved picture rather than drawn where it is.
    var isTransformed: Bool { !stageTransform.isIdentity || isAnimating }

    private func setStageTransform(_ transform: CGAffineTransform) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.layer?.sublayerTransform = CATransform3DMakeAffineTransform(transform)
        CATransaction.commit()
    }

    /// Fitting and the zoom buttons glide there, as one layer animation, then draw sharp.
    private func animate(to camera: DesignCamera) {
        guard let layer = stage.layer else { return settle() }
        let from = layer.presentation()?.sublayerTransform ?? layer.sublayerTransform
        let to = CATransform3DMakeAffineTransform(model.canvas.rendered.transform(to: camera))
        let spring = CASpringAnimation(perceptualDuration: 0.4, bounce: 0)
        spring.keyPath = "sublayerTransform"
        spring.fromValue = NSValue(caTransform3D: from)
        spring.toValue = NSValue(caTransform3D: to)
        isAnimating = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isAnimating else { return }
                self.isAnimating = false
                self.settle()
            }
        }
        layer.sublayerTransform = to
        layer.add(spring, forKey: "camera")
        CATransaction.commit()
        dots.update(camera: camera)
    }
}

/// The dot grid, as two replicator layers: the GPU repeats one dot, so moving it is two numbers.
final class DesignDotsView: NSView {
    private let rows = CAReplicatorLayer()
    private let columns = CAReplicatorLayer()
    private let dot = CALayer()
    private var camera: DesignCamera?

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        dot.cornerRadius = 0.75
        columns.addSublayer(dot)
        rows.addSublayer(columns)
        layer?.addSublayer(rows)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// The colors follow the appearance.
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Theme.NS.background.cgColor
            dot.backgroundColor = Theme.NS.ink.withAlphaComponent(0.099).cgColor
        }
    }

    /// Where the first dot sits and how far apart they are, for a camera and a size.
    nonisolated static func grid(for camera: DesignCamera) -> (origin: CGPoint, spacing: CGFloat) {
        // Dots thin out as the board shrinks, so they never turn into noise.
        var spacing = 24 * camera.zoom
        while spacing < 14 { spacing *= 2 }
        func start(_ offset: CGFloat) -> CGFloat {
            let phase = offset.truncatingRemainder(dividingBy: spacing)
            return phase < 0 ? phase : phase - spacing
        }
        return (CGPoint(x: start(camera.offset.width), y: start(camera.offset.height)), spacing)
    }

    func update(camera: DesignCamera) {
        self.camera = camera
        let (origin, spacing) = Self.grid(for: camera)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rows.frame = bounds
        columns.frame = bounds
        rows.instanceCount = Int(bounds.width / spacing) + 2
        rows.instanceTransform = CATransform3DMakeTranslation(spacing, 0, 0)
        columns.instanceCount = Int(bounds.height / spacing) + 2
        columns.instanceTransform = CATransform3DMakeTranslation(0, spacing, 0)
        dot.frame = CGRect(x: origin.x, y: origin.y, width: 1.5, height: 1.5)
        CATransaction.commit()
    }

    /// Where the first dot is composited, in `target`'s coordinates, for tests.
    func firstDot(in target: CALayer) -> CGPoint {
        dot.convert(CGPoint.zero, to: target)
    }
}

/// Takes the trackpad before SwiftUI can: two fingers pan, a pinch or ⌘-scroll zooms.
final class DesignBoardHostingView: NSHostingView<DesignCanvasSurface> {
    weak var canvasView: DesignCanvasView?
    var design: DesignModel?
    private var monitor: Any?

    override var acceptsFirstResponder: Bool { true }

    /// A click on the canvas picks what's under it, even as the click that brings the window forward.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Keys act on the selection only once the canvas was clicked, so typing elsewhere is never taken.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown]) { [weak self] event in
            // Local monitors run on the main thread, with an event that's only ever used there.
            nonisolated(unsafe) let event = event
            nonisolated(unsafe) var result: NSEvent? = event
            MainActor.assumeIsolated {
                if let self { result = self.handle(event) }
            }
            return result
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let window, event.window === window, !isHiddenOrHasHiddenAncestor else { return event }
        if event.type == .leftMouseDown {
            if bounds.contains(convert(event.locationInWindow, from: nil)) {
                // Clicks pick what's drawn where it is, so a moved picture of the board goes first.
                if let canvasView, canvasView.isTransformed { canvasView.settle() }
                if let superview, hitTest(superview.convert(event.locationInWindow, from: nil)) != nil {
                    window.makeFirstResponder(self)
                }
            }
            return event
        }
        guard window.firstResponder === self, let design else { return event }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let command = flags.contains(.command), shift = flags.contains(.shift)
        let canvas = design.canvas
        switch (event.keyCode, event.charactersIgnoringModifiers?.lowercased()) {
        case (_, "z") where command:
            if shift { design.redo() } else { design.undo() }
        case (_, "d") where command:
            design.duplicateSelected()
        case (51, _), (117, _):
            design.deleteSelected()
        case (53, _):
            design.selectParent()
        // Figma's and the Mac's zoom keys: ⇧1 fits, ⇧0 or ⌘0 is 100%, ⌘+ and ⌘- step.
        case (18, _) where shift && !command:
            canvas.fit()
        case (29, _) where (shift || command):
            canvas.actualSize()
        case (24, _) where command, (69, _) where command:
            canvas.zoomFromCenter(by: 1.25)
        case (27, _) where command, (78, _) where command:
            canvas.zoomFromCenter(by: 0.8)
        default:
            return event
        }
        return nil
    }

    /// Follows the trackpad's phases so the board is drawn sharp once, when the fingers lift (or
    /// the momentum stops), never in the middle. A mouse wheel has no phases and settles on a timer.
    private func track(_ event: NSEvent) {
        guard let canvasView else { return }
        let active: NSEvent.Phase = [.began, .changed, .mayBegin]
        if !event.phase.intersection(active).isEmpty || !event.momentumPhase.intersection(active).isEmpty {
            canvasView.isGesturing = true
        }
    }

    private func finish(_ event: NSEvent) {
        guard let canvasView else { return }
        let done: NSEvent.Phase = [.ended, .cancelled]
        // A scroll that ends may still hand over to momentum, which brings its own events; the
        // short timer settles it if none come.
        if !event.momentumPhase.intersection(done).isEmpty || (event.type == .magnify && !event.phase.intersection(done).isEmpty) {
            canvasView.isGesturing = false
            canvasView.settle()
        } else if !event.phase.intersection(done).isEmpty {
            canvasView.isGesturing = false
        }
    }

    override func scrollWheel(with event: NSEvent) {
        guard let canvas = design?.canvas else { return super.scrollWheel(with: event) }
        track(event)
        defer { finish(event) }
        if event.modifierFlags.contains(.command) {
            canvas.zoom(by: exp(event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.01 : 0.08)), around: flipped(event))
        } else {
            // A mouse wheel moves in lines, a trackpad in points; momentum arrives as more events.
            let step = event.hasPreciseScrollingDeltas ? 1.0 : 10.0
            canvas.pan(by: CGSize(width: event.scrollingDeltaX * step, height: event.scrollingDeltaY * step))
        }
    }

    override func magnify(with event: NSEvent) {
        guard let canvas = design?.canvas else { return super.magnify(with: event) }
        track(event)
        canvas.zoom(by: 1 + event.magnification, around: flipped(event))
        finish(event)
    }

    /// A two-finger double tap goes between 100% and everything.
    override func smartMagnify(with event: NSEvent) {
        guard let canvas = design?.canvas else { return super.smartMagnify(with: event) }
        if abs(canvas.zoom - 1) < 0.01 { canvas.fit() } else { canvas.actualSize(around: flipped(event)) }
    }

    private func flipped(_ event: NSEvent) -> CGPoint {
        // In the canvas's own points, which a moved picture of the board doesn't change.
        let target: NSView = canvasView ?? self
        let point = target.convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x, y: target.isFlipped ? point.y : target.bounds.height - point.y)
    }
}

/// Puts the canvas in the window.
struct DesignCanvasContainer: NSViewRepresentable {
    let model: DesignModel

    func makeNSView(context: Context) -> DesignCanvasView {
        DesignCanvasView(model: model)
    }

    func updateNSView(_ view: DesignCanvasView, context: Context) {}
}

/// The endless board's SwiftUI side: every screen, and the gestures on the space between them.
struct DesignCanvasSurface: View {
    let model: DesignModel
    @State private var lastDrag = CGSize.zero

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { model.select(nil) }
            DesignBoardLayer(model: model)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 3)
                .onChanged { value in
                    model.canvas.pan(by: CGSize(width: value.translation.width - lastDrag.width, height: value.translation.height - lastDrag.height))
                    lastDrag = value.translation
                }
                .onEnded { _ in lastDrag = .zero }
        )
    }
}

/// Reads only the settled camera, so the board is laid out and drawn when a gesture rests.
private struct DesignBoardLayer: View {
    let model: DesignModel

    var body: some View {
        let camera = model.canvas.rendered
        DesignBoard(model: model)
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: \.size) { size in
                model.canvas.contentSize = size
                if !model.canvas.hasMoved { model.canvas.fit() }
            }
            .scaleEffect(camera.zoom, anchor: .topLeading)
            .offset(camera.offset)
            // The board is usually bigger than the canvas. Laid out at its own size it would make
            // the hosting view centre it, shifting every screen by half the overflow, off screen.
            // A zero-size frame pinned to the top-left keeps the camera the only thing placing it.
            .frame(width: 0, height: 0, alignment: .topLeading)
    }
}

/// Screens in rows by group, in file order.
struct DesignBoard: View {
    let model: DesignModel
    /// The board's own points, unscaled, where screens record their frames.
    nonisolated static let space = "designBoard"

    var body: some View {
        let document = model.document
        let theme = DesignTheme(document: document)
        let culled = model.canvas.culled
        let selected = model.element == nil ? model.selection : nil
        VStack(alignment: .leading, spacing: 110) {
            if !document.kit.isEmpty { DesignKitBoard(document: document, theme: theme, model: model).equatable() }
            ForEach(Self.rows(document.screens), id: \.title) { row in
                VStack(alignment: .leading, spacing: 34) {
                    if !row.title.isEmpty {
                        Text(row.title)
                            .font(.vibex(size: 26, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    HStack(alignment: .top, spacing: 84) {
                        ForEach(row.screens) { screen in
                            // Equatable, so a frame is drawn again only when its own file, the
                            // shared look, its selection or its culling changed.
                            DesignFrame(screen: screen, theme: theme, model: model, isSelected: selected == screen.id, isCulled: culled.contains(screen.id))
                                .equatable()
                                .transition(.opacity.combined(with: .scale(scale: 0.97)))
                        }
                    }
                }
            }
        }
        .coordinateSpace(.named(Self.space))
        .animation(.spring(response: 0.4, dampingFraction: 1), value: document.screens.map(\.id))
    }

    struct Row { var title: String; var screens: [DesignScreen] }

    /// Groups keep the order they first appear in.
    nonisolated static func rows(_ screens: [DesignScreen]) -> [Row] {
        var rows: [Row] = []
        var index: [String: Int] = [:]
        for screen in screens {
            let title = screen.group ?? ""
            if let at = index[title] {
                rows[at].screens.append(screen)
            } else {
                index[title] = rows.count
                rows.append(Row(title: title, screens: [screen]))
            }
        }
        return rows
    }
}

/// One screen with its name above it. A click selects it, so the next message is about it.
struct DesignFrame: View, Equatable {
    let screen: DesignScreen
    let theme: DesignTheme
    let model: DesignModel
    let isSelected: Bool
    /// Far out of view: a plain card the screen's size stands in for it.
    let isCulled: Bool

    nonisolated static func == (a: Self, b: Self) -> Bool {
        MainActor.assumeIsolated {
            a.isSelected == b.isSelected && a.isCulled == b.isCulled && a.model === b.model && a.theme == b.theme && a.screen == b.screen
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(screen.name)
                .font(.vibex(size: 19, weight: .medium))
                .foregroundStyle(isSelected ? Theme.accent : Theme.muted)
                .lineLimit(1)
            Group {
                if let error = screen.error {
                    failure(error)
                } else {
                    // A screen far out of view stays built and laid out, only not drawn: building it
                    // again from its JSON when it came back was the slow part of zooming out.
                    DesignScreenView(screen: screen, theme: theme)
                        .environment(\.designEditing, DesignEditing(model: model, screen: screen.id))
                        // One Metal pass per screen instead of a layer for every text and shape.
                        .drawingGroup()
                        .designOutlines(model: model, screen: screen.id)
                        .opacity(isCulled ? 0 : 1)
                        .background {
                            if isCulled {
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(Theme.card)
                            }
                        }
                }
            }
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(DesignBoard.space)) }) { [model, id = screen.id] frame in
                model.canvas.screenFrames[id] = frame
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius + 5, style: .continuous)
                    .strokeBorder(Theme.accent, lineWidth: 4)
                    .padding(-5)
                    .opacity(isSelected ? 1 : 0)
            }
            .contentShape(Rectangle())
            .onTapGesture { [model, id = screen.id] in model.select(id) }
        }
    }

    private var cornerRadius: CGFloat {
        switch screen.device.chrome {
        case .phone: 56
        case .tablet: 30
        case .android: 38
        case .browser: 12
        case .none: 8
        }
    }

    /// One bad file stays one bad frame, with the way out next to it.
    private func failure(_ error: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IconView(.alert, size: 26).foregroundStyle(Theme.red)
            Text("This screen didn't load").font(.vibex(size: 20, weight: .semibold)).foregroundStyle(Theme.text)
            Text(error).font(.vibex(size: 15)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            Button("Ask Claude to Fix It") { [model, screen] in model.fix(screen) }.buttonStyle(.primary)
        }
        .padding(28)
        .frame(width: 393, alignment: .leading)
        .frame(minHeight: 300, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.red.opacity(0.4)))
    }
}


/// Screens as images, for Claude to look at its own work and for the user to copy.
enum DesignSnapshot {
    /// One screen, or the whole board when `screen` is nil. Waits for pictures first.
    static func image(of document: DesignDocument, screen: String? = nil, scale: CGFloat = 2) async -> NSImage? {
        await DesignImageStore.shared.preload(document)
        let theme = DesignTheme(document: document)
        let renderer: ImageRenderer<AnyView>
        if screen?.lowercased() == "kit" {
            renderer = ImageRenderer(content: AnyView(DesignKitBoard(document: document, theme: theme, model: nil).padding(30).background(Theme.background).fixedSize()))
        } else if let screen, let found = document.screens.first(where: { $0.id == screen || $0.name.lowercased() == screen.lowercased() }) {
            renderer = ImageRenderer(content: AnyView(DesignScreenView(screen: found, theme: theme).padding(16).background(Theme.background).fixedSize()))
        } else {
            renderer = ImageRenderer(content: AnyView(
                HStack(alignment: .top, spacing: 40) {
                    ForEach(document.screens.filter { $0.error == nil }) { DesignScreenView(screen: $0, theme: theme) }
                }
                .padding(30).background(Theme.background).fixedSize()
            ))
        }
        renderer.scale = scale
        return renderer.nsImage
    }

    static func jpeg(_ image: NSImage, maxWidth: CGFloat) -> Data? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let ratio = min(maxWidth / CGFloat(cg.width), 1)
        let width = Int(CGFloat(cg.width) * ratio), height = Int(CGFloat(cg.height) * ratio)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let scaled = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: scaled).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }
}
