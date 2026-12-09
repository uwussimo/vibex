import AppKit
import IOSurface
import QuartzCore

/// Draws a simulator's framebuffer inside an iPhone frame, and turns the Mac's input into the device's:
/// clicks and drags into touches, trackpad scrolling into a finger drag, pinch and rotate into two
/// fingers, and the keyboard into a hardware keyboard.
///
/// The keyboard is captured, not borrowed through the responder chain: clicking the device gives it
/// every key, modifier and ⌘V until something else is clicked or focused, whatever SwiftUI does with
/// focus meanwhile.
final class SimulatorDisplayView: NSView {
    var screenSize: CGSize = CGSize(width: 1179, height: 2556) {
        didSet { needsLayout = true }
    }
    /// Decides the frame: an all-screen iPhone gets one, with a Dynamic Island when it has one.
    var deviceName = "" {
        didSet { needsLayout = true }
    }
    var input: SimulatorInput? {
        didSet { if input == nil { capturesKeyboard = false } }
    }
    var isPaused = false

    /// The hardware drawn around the screen; what layout and the column's width allow for.
    var bezel: SimulatorDisplayGeometry.Bezel {
        SimulatorDeviceFrame.wantsFrame(deviceName: deviceName, screen: screenSize) ? .iPhone : .none
    }

    private let screenLayer = CALayer()
    private let deviceFrame = SimulatorDeviceFrame()
    private var surface: IOSurface?
    private var screenRect: CGRect = .zero
    private var bodyRect: CGRect = .zero

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        screenLayer.contentsGravity = .resize
        screenLayer.minificationFilter = .trilinear
        screenLayer.magnificationFilter = .linear
        screenLayer.backgroundColor = NSColor.black.cgColor
        screenLayer.masksToBounds = true
        screenLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "cornerRadius": NSNull()]
        screenLayer.isHidden = true
        deviceFrame.back.isHidden = true
        deviceFrame.front.isHidden = true
        layer?.addSublayer(deviceFrame.back)
        layer?.addSublayer(screenLayer)
        layer?.addSublayer(deviceFrame.front)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { false }
    /// The first click on an inactive window already touches the device.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - Surface

    func setSurface(_ newSurface: IOSurface?) {
        surface = newSurface
        screenLayer.contents = newSurface
        // No device: hide the black screen so the empty state stands alone.
        screenLayer.isHidden = newSurface == nil
        if let newSurface {
            screenSize = CGSize(width: IOSurfaceGetWidth(newSurface), height: IOSurfaceGetHeight(newSurface))
        }
        needsLayout = true
    }

    /// Called once per main-loop pass when the guest rendered a frame. Re-assigning the contents is
    /// how CoreAnimation learns the surface changed; it is zero-copy.
    func frameDidRender() {
        guard !isPaused, let surface, window != nil, !isHiddenOrHasHiddenAncestor else { return }
        screenLayer.contents = nil
        screenLayer.contents = surface
    }

    override func layout() {
        super.layout()
        let bezel = bezel
        screenRect = SimulatorDisplayGeometry.fitRect(screen: screenSize, in: bounds, inset: 8, bezel: bezel)
        bodyRect = SimulatorDisplayGeometry.bodyRect(screen: screenRect, bezel: bezel)
        screenLayer.frame = screenRect
        // iPhone screens are ~13% of their width in corner radius; the masked surface already has
        // transparent corners, so this only matters as a safety net.
        screenLayer.cornerRadius = (screenRect.width * 0.13).rounded()
        screenLayer.contentsScale = window?.backingScaleFactor ?? 2
        let framed = bezel != .none && surface != nil && !screenRect.isEmpty
        deviceFrame.back.isHidden = !framed
        deviceFrame.front.isHidden = !framed
        if framed {
            deviceFrame.layout(screen: screenRect, bezel: bezel, screenRadius: screenLayer.cornerRadius,
                         hasIsland: SimulatorDeviceFrame.hasDynamicIsland(deviceName: deviceName))
        }
        needsDisplay = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    /// A ring around the device while it has the keyboard.
    override func draw(_ dirtyRect: NSRect) {
        guard capturesKeyboard, !bodyRect.isEmpty else { return }
        let radius = bezel == .none ? screenLayer.cornerRadius : deviceFrame.bodyRadius
        let ring = NSBezierPath(roundedRect: bodyRect.insetBy(dx: -4, dy: -4), xRadius: radius + 4, yRadius: radius + 4)
        ring.lineWidth = 2
        NSColor.controlAccentColor.withAlphaComponent(0.7).setStroke()
        ring.stroke()
    }

    // MARK: - Keyboard capture

    private(set) var capturesKeyboard = false {
        didSet {
            guard capturesKeyboard != oldValue else { return }
            if !capturesKeyboard { releaseKeys() }
            needsDisplay = true
        }
    }
    private var keyMonitor: Any?
    private var responderObservation: NSKeyValueObservation?
    private var resignObserver: NSObjectProtocol?
    private var capturedAt = Date.distantPast
    private var heldKeys: Set<UInt16> = []
    private var heldModifiers: Set<UInt32> = []

    /// Gives the device the keyboard, as a click on it does.
    func captureKeyboard() {
        capturedAt = Date()
        capturesKeyboard = input != nil
        if window?.firstResponder !== self { window?.makeFirstResponder(self) }
    }

    override func becomeFirstResponder() -> Bool {
        capturedAt = Date()
        if input != nil { capturesKeyboard = true }
        return super.becomeFirstResponder()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        responderObservation = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        capturesKeyboard = false
        guard let window else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            // Local monitors run on the main thread, with an event that's only ever used there.
            nonisolated(unsafe) let event = event
            nonisolated(unsafe) var result: NSEvent? = event
            MainActor.assumeIsolated {
                if let self { result = self.handle(event) }
            }
            return result
        }
        // Moving the keyboard on purpose (⌘1, the palette, a field) ends the capture. A view grabbing
        // focus in the moment right after the click that captured it doesn't.
        responderObservation = window.observe(\.firstResponder, options: [.new]) { [weak self] window, _ in
            MainActor.assumeIsolated {
                guard let self, self.capturesKeyboard, window.firstResponder !== self else { return }
                if Date().timeIntervalSince(self.capturedAt) > 0.5 { self.capturesKeyboard = false }
            }
        }
        // Keys held while the window goes to the back would never come up on the device.
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.releaseKeys() }
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let window, event.window === window else { return event }
        switch event.type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            // A click anywhere else gives the keyboard back.
            if !isClickOnSelf(event) { capturesKeyboard = false }
            return event
        default:
            guard capturesKeyboard, let input else { return event }
            guard !isHiddenOrHasHiddenAncestor else {
                capturesKeyboard = false
                return event
            }
            return forward(event, to: input) ? nil : event
        }
    }

    private func isClickOnSelf(_ event: NSEvent) -> Bool {
        guard !isHiddenOrHasHiddenAncestor, let superview else { return false }
        let hit = superview.hitTest(superview.convert(event.locationInWindow, from: nil))
        return hit === self
    }

    /// True when the device took the key.
    private func forward(_ event: NSEvent, to input: SimulatorInput) -> Bool {
        let command = event.modifierFlags.contains(.command)
        switch event.type {
        case .flagsChanged:
            if event.keyCode == HIDKeyboard.capsLockKeyCode {
                input.usage(HIDKeyboard.capsLock, down: true)
                input.usage(HIDKeyboard.capsLock, down: false)
                return true
            }
            guard let (modifier, down) = HIDKeyboard.modifierChange(keyCode: event.keyCode, flags: event.modifierFlags.rawValue) else {
                return false // Command stays the Mac's
            }
            if down { heldModifiers.insert(modifier.usage) } else { heldModifiers.remove(modifier.usage) }
            input.usage(modifier.usage, down: down)
            return true
        case .keyDown:
            if command {
                // ⌘V pastes the Mac's clipboard into the device; other ⌘ shortcuts are the Mac's.
                guard event.charactersIgnoringModifiers?.lowercased() == "v", let text = NSPasteboard.general.string(forType: .string) else { return false }
                Task { await input.paste(text) }
                return true
            }
            // A held key repeats on the device by itself.
            if event.isARepeat { return true }
            heldKeys.insert(event.keyCode)
            input.key(event)
            return true
        case .keyUp:
            guard heldKeys.remove(event.keyCode) != nil else { return !command }
            input.key(event)
            return true
        default:
            return false
        }
    }

    private func releaseKeys() {
        guard let input else {
            heldKeys.removeAll()
            heldModifiers.removeAll()
            return
        }
        for code in heldKeys { input.keyUp(code: code) }
        for usage in heldModifiers { input.usage(usage, down: false) }
        heldKeys.removeAll()
        heldModifiers.removeAll()
    }

    // MARK: - Mouse → touch

    /// Option-drag pinches around the screen's center, like Simulator.app.
    private var mousePinch = false
    private var isTouching = false

    override func mouseDown(with event: NSEvent) {
        captureKeyboard()
        let point = convert(event.locationInWindow, from: nil)
        if bezel != .none, deviceFrame.sideButtonRect.contains(point) {
            input?.press(.lock)
            return
        }
        guard screenRect.contains(point), let input else { return }
        isTouching = true
        mousePinch = event.modifierFlags.contains(.option)
        sendMouse(point, phase: .began, to: input)
    }

    override func mouseDragged(with event: NSEvent) {
        guard isTouching, let input else { return }
        sendMouse(convert(event.locationInWindow, from: nil), phase: .moved, to: input)
    }

    override func mouseUp(with event: NSEvent) {
        guard isTouching, let input else { return }
        isTouching = false
        sendMouse(convert(event.locationInWindow, from: nil), phase: .ended, to: input)
        mousePinch = false
    }

    private func sendMouse(_ point: CGPoint, phase: SimulatorInput.Phase, to input: SimulatorInput) {
        let finger = ratio(point)
        if mousePinch {
            input.fingers(finger, CGPoint(x: 1 - finger.x, y: 1 - finger.y), phase: phase)
        } else {
            input.fingers(finger, phase: phase)
        }
    }

    private func ratio(_ point: CGPoint) -> CGPoint {
        SimulatorDisplayGeometry.ratio(for: point, in: screenRect)
    }

    // MARK: - Trackpad scrolling → a finger drag

    private var scrollAnchor: CGPoint?
    private var scrollTravel = CGSize.zero
    private var scrollFinger: CGPoint?
    private var wheelEnd: DispatchWorkItem?

    /// Two fingers on the trackpad move one finger on the screen, starting under the pointer. When they
    /// lift, the finger does, and the device flings with the speed it had, so momentum is its own.
    override func scrollWheel(with event: NSEvent) {
        guard let input, !screenRect.isEmpty else { return super.scrollWheel(with: event) }
        // The device runs its own momentum once the finger lifts.
        guard event.momentumPhase.isEmpty else { return }
        let point = convert(event.locationInWindow, from: nil)
        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
        let delta = CGSize(width: event.scrollingDeltaX * scale, height: event.scrollingDeltaY * scale)

        if event.phase.isEmpty {
            // A mouse wheel: short drags, ended once the wheel rests.
            if scrollAnchor == nil {
                guard screenRect.contains(point) else { return }
                beginScroll(at: point)
            }
            moveScroll(by: delta, input: input)
            wheelEnd?.cancel()
            let end = DispatchWorkItem { [weak self] in self?.endScroll() }
            wheelEnd = end
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: end)
            return
        }
        if event.phase.contains(.began) || event.phase.contains(.mayBegin) {
            if scrollAnchor == nil, screenRect.contains(point) { beginScroll(at: point) }
        }
        if event.phase.contains(.changed) { moveScroll(by: delta, input: input) }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) { endScroll() }
    }

    private func beginScroll(at point: CGPoint) {
        scrollAnchor = point
        scrollTravel = .zero
        scrollFinger = nil
    }

    private func moveScroll(by delta: CGSize, input: SimulatorInput) {
        guard let anchor = scrollAnchor else { return }
        scrollTravel.width += delta.width
        scrollTravel.height += delta.height
        let finger = CGPoint(x: anchor.x + scrollTravel.width, y: anchor.y + scrollTravel.height)
        if scrollFinger == nil {
            // Touch down only once the fingers really move, so resting them never taps a button.
            guard hypot(scrollTravel.width, scrollTravel.height) > 3 else { return }
            input.fingers(ratio(anchor), phase: .began)
        }
        scrollFinger = finger
        input.fingers(ratio(finger), phase: .moved)
    }

    private func endScroll() {
        wheelEnd?.cancel()
        wheelEnd = nil
        if let finger = scrollFinger { input?.fingers(ratio(finger), phase: .ended) }
        scrollAnchor = nil
        scrollFinger = nil
    }

    // MARK: - Pinch and rotate → two fingers

    private struct TwoFingers {
        var center: CGPoint
        var gap: CGFloat
        var angle: CGFloat
    }

    private var pinch: TwoFingers?
    private var pinchGestures = 0

    override func magnify(with event: NSEvent) {
        twoFingerGesture(event) { $0.gap *= 1 + event.magnification }
    }

    override func rotate(with event: NSEvent) {
        // Counterclockwise degrees on the trackpad; the view's y axis points down.
        twoFingerGesture(event) { $0.angle -= CGFloat(event.rotation) * .pi / 180 }
    }

    /// A two-finger double-tap on the trackpad double-taps the screen, which zooms in Safari, Maps and Photos.
    override func smartMagnify(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard screenRect.contains(point), let input else { return }
        let finger = ratio(point)
        Task { @MainActor in
            for _ in 0..<2 {
                input.fingers(finger, phase: .began)
                try? await Task.sleep(for: .milliseconds(40))
                input.fingers(finger, phase: .ended)
                try? await Task.sleep(for: .milliseconds(70))
            }
        }
    }

    private func twoFingerGesture(_ event: NSEvent, update: (inout TwoFingers) -> Void) {
        guard let input else { return }
        switch event.phase {
        case .began:
            pinchGestures += 1
            guard pinch == nil else { return }
            let point = convert(event.locationInWindow, from: nil)
            guard screenRect.contains(point) else { return }
            let gap = (screenRect.width * 0.12).rounded()
            // Keep both fingers on the glass.
            let center = CGPoint(x: min(max(point.x, screenRect.minX + gap + 4), screenRect.maxX - gap - 4), y: point.y)
            let fingers = TwoFingers(center: center, gap: gap, angle: 0)
            pinch = fingers
            sendPinch(fingers, phase: .began, to: input)
        case .changed:
            guard var fingers = pinch else { return }
            update(&fingers)
            fingers.gap = min(max(fingers.gap, 10), screenRect.width * 0.48)
            pinch = fingers
            sendPinch(fingers, phase: .moved, to: input)
        case .ended, .cancelled:
            pinchGestures = max(0, pinchGestures - 1)
            guard pinchGestures == 0, let fingers = pinch else { return }
            sendPinch(fingers, phase: .ended, to: input)
            pinch = nil
        default:
            break
        }
    }

    private func sendPinch(_ fingers: TwoFingers, phase: SimulatorInput.Phase, to input: SimulatorInput) {
        let (a, b) = SimulatorDisplayGeometry.fingers(center: fingers.center, gap: fingers.gap, angle: fingers.angle)
        input.fingers(ratio(a), ratio(b), phase: phase)
    }
}
