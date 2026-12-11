import AppKit
import Darwin
import os

/// Builds Indigo HID messages and sends them to a simulator. Touch messages follow idb's recipe: take
/// a touch contact from SimulatorKit's mouse builder and wrap it in a single-touch envelope.
final class SimulatorInput {
    enum Button: Int32 {
        case home = 0
        case lock = 1
    }

    enum Phase {
        case began, moved, ended

        /// The AppKit mouse event type SimulatorKit's builder expects: down, dragged, up. A two-finger
        /// gesture only registers when its moves are sent as drags.
        var eventType: UInt {
            switch self {
            case .began: 1
            case .moved: 6
            case .ended: 2
            }
        }
    }

    let udid: String
    private let bridge: CoreSimulatorBridge
    private let device: CoreSimulatorBridge.Device
    private let queue = DispatchQueue(label: "com.yusuf.vibex.hid", qos: .userInteractive)
    /// Xcode 27's touch and keyboard route; nil on older Xcodes, where Indigo does everything.
    private let dtuhid: DTUHIDTransport?
    /// The legacy Indigo client. On Xcode 27 only hardware buttons use it, so it's opened on the
    /// first button press rather than up front.
    private var legacyClient: SimHIDClientProxy?
    /// Whether a finger is down on the `dtuhid` route, so a repeated "down" becomes a move.
    private var touching = false
    private var warnedAboutTwoFingers = false

    init(bridge: CoreSimulatorBridge, device: CoreSimulatorBridge.Device) throws {
        self.bridge = bridge
        self.device = device
        udid = device.udid
        if DTUHIDTransport.isRequired {
            dtuhid = DTUHIDTransport(device: device.object)
            Log.simulator.info("Simulator input goes through dtuhidd (CoreSimulator 1155.4 or later)")
        } else {
            dtuhid = nil
            legacyClient = try bridge.makeHIDClient(for: device)
        }
    }

    private func legacy() -> SimHIDClientProxy? {
        if let legacyClient { return legacyClient }
        do {
            legacyClient = try bridge.makeHIDClient(for: device)
        } catch {
            Log.simulator.error("Could not open the legacy HID client: \(error.localizedDescription, privacy: .public)")
        }
        return legacyClient
    }

    /// One or two fingers, at 0…1 ratios of the screen. Sent as SimulatorKit's builder lays the message
    /// out, so it stays right whatever record size the installed Xcode uses.
    func fingers(_ first: CGPoint, _ second: CGPoint? = nil, phase: Phase) {
        let a = Self.clamped(first)
        if let dtuhid {
            // dtuhidd takes one contact. Rather than turn a pinch into a stray drag, it's skipped.
            guard second == nil else {
                if !warnedAboutTwoFingers {
                    warnedAboutTwoFingers = true
                    Log.simulator.info("Two-finger gestures aren't available through dtuhidd yet")
                }
                return
            }
            switch phase {
            case .began:
                touching = true
                dtuhid.touch(x: a.x, y: a.y, phase: .start)
            case .moved:
                guard touching else { return }
                dtuhid.touch(x: a.x, y: a.y, phase: .position)
            case .ended:
                guard touching else { return }
                touching = false
                dtuhid.touch(x: a.x, y: a.y, phase: .end)
            }
            return
        }
        send(Self.fingerMessage(bridge: bridge, a, second.map(Self.clamped), phase: phase))
    }

    /// Xcode 26's SimulatorKit builds nothing for a drag (type 6) and returns NULL: a move then goes
    /// as a touch down at the new position, which Indigo reads as the finger moving there.
    static func fingerMessage(bridge: CoreSimulatorBridge, _ first: CGPoint, _ second: CGPoint?, phase: Phase) -> UnsafeMutableRawPointer? {
        func build(_ type: UInt) -> UnsafeMutableRawPointer? {
            var a = first
            let size = CGSize(width: 1, height: 1)
            guard var b = second else { return bridge.mouseMessage(&a, nil, 0x32, type, size, 0) }
            return bridge.mouseMessage(&a, &b, 0x32, type, size, 0)
        }
        if let message = build(phase.eventType) { return message }
        guard phase == .moved else { return nil }
        return build(Phase.began.eventType)
    }

    private static func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), 1), y: min(max(point.y, 0), 1))
    }

    /// `ratio` is 0…1 from the top-left of the screen. A move is a `down` at the new position.
    func touch(ratio: CGPoint, down: Bool) {
        var point = CGPoint(x: min(max(ratio.x, 0), 1), y: min(max(ratio.y, 0), 1))
        if dtuhid != nil {
            fingers(point, phase: down ? (touching ? .moved : .began) : .ended)
            return
        }
        guard let source = bridge.mouseMessage(&point, nil, 0x32, UInt(down ? 1 : 2), CGSize(width: 1, height: 1), 0) else {
            Log.simulator.error("SimulatorKit built no touch message")
            return
        }
        source.storeBytes(of: Double(point.x), toByteOffset: 0x3c, as: Double.self)
        source.storeBytes(of: Double(point.y), toByteOffset: 0x44, as: Double.self)
        let message = IndigoEnvelope.singleTouch(contact: UnsafeRawBufferPointer(start: source + 0x30, count: IndigoEnvelope.touchSize))
        free(source)
        send(message)
    }

    /// A Mac key press or release. SimulatorKit maps it by key code, so it doesn't matter which
    /// keyboard layout the Mac uses. Modifiers don't go through here: see `usage(_:down:)`.
    func key(_ event: NSEvent) {
        if let dtuhid {
            guard let usage = MacKeyUsage.usage(forKeyCode: event.keyCode) else { return }
            dtuhid.key(usage: usage, down: event.type == .keyDown)
            return
        }
        send(bridge.keyboardMessage(event))
    }

    /// Releases a key that went down, for when the keyboard moves elsewhere while it's held.
    func keyUp(code: UInt16) {
        guard let event = NSEvent.keyEvent(with: .keyUp, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)
        else { return }
        key(event)
    }

    /// A raw HID keyboard usage down or up: Shift, Control, Option, Caps Lock, Command. SimulatorKit's
    /// NSEvent builder ignores modifier changes, so they're sent like this.
    func usage(_ usage: UInt32, down: Bool) {
        if let dtuhid { return dtuhid.key(usage: usage, down: down) }
        send(bridge.keyboardArbitrary(Int32(bitPattern: usage), down ? 1 : 2))
    }

    /// Puts `text` on the device's pasteboard and presses ⌘V there, so any text pastes, in any script.
    func paste(_ text: String) async {
        do {
            try await Simctl().pbcopy(text, udid: udid)
        } catch {
            Log.simulator.error("pbcopy failed: \(error.localizedDescription, privacy: .public)")
            return
        }
        usage(HIDKeyboard.leftCommand, down: true)
        try? await Task.sleep(for: .milliseconds(20))
        usage(0x19, down: true) // v
        try? await Task.sleep(for: .milliseconds(20))
        usage(0x19, down: false)
        usage(HIDKeyboard.leftCommand, down: false)
    }

    /// One HID usage down or up, with an optional shift.
    func keyStroke(_ stroke: HIDKeyboard.Stroke, down: Bool) {
        if stroke.shift, down { usage(HIDKeyboard.leftShift, down: true) }
        usage(stroke.usage, down: down)
        if stroke.shift, !down { usage(HIDKeyboard.leftShift, down: false) }
    }

    /// Types text with the US layout. Returns the characters it could not type.
    func type(_ text: String) async -> String {
        var skipped = ""
        for character in text {
            guard let stroke = HIDKeyboard.stroke(for: character) else { skipped.append(character); continue }
            keyStroke(stroke, down: true)
            try? await Task.sleep(for: .milliseconds(12))
            keyStroke(stroke, down: false)
            try? await Task.sleep(for: .milliseconds(12))
        }
        return skipped
    }

    func pressKey(named name: String) async -> Bool {
        guard let stroke = HIDKeyboard.stroke(forKeyName: name) else { return false }
        keyStroke(stroke, down: true)
        try? await Task.sleep(for: .milliseconds(30))
        keyStroke(stroke, down: false)
        return true
    }

    /// Hardware buttons stay on Indigo even on Xcode 27, where dtuhidd doesn't carry them.
    func button(_ button: Button, down: Bool) {
        send(bridge.buttonMessage(button.rawValue, down ? 1 : 2, 0x33))
    }

    func press(_ button: Button) {
        self.button(button, down: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in self?.button(button, down: false) }
    }

    /// Sends a builder's message on the legacy client. A NULL from the builder is dropped here: passed
    /// on, SimulatorKit dereferences it on its HID queue and the app crashes.
    private func send(_ message: UnsafeMutableRawPointer?) {
        guard let message else {
            Log.simulator.error("SimulatorKit built no HID message; not sending it")
            return
        }
        guard let client = legacy() else {
            free(message)
            return
        }
        client.send(message: message, freeWhenDone: true, completionQueue: queue) { error in
            if let error { Log.simulator.error("HID send failed: \(error.localizedDescription, privacy: .public)") }
        }
    }
}

/// The Indigo single-touch wire envelope (see idb's Indigo.h). Pure bytes, so it is unit-testable.
nonisolated enum IndigoEnvelope {
    static let payloadSize = 0x90
    static let touchSize = 0x70
    static let messageSize = 0x20 + payloadSize * 2

    /// Wraps a 0x70-byte IndigoTouch contact into a 0x140-byte single-touch message (malloc'd).
    static func singleTouch(contact: UnsafeRawBufferPointer) -> UnsafeMutableRawPointer {
        precondition(contact.count == touchSize)
        let message = calloc(1, messageSize)!
        message.storeBytes(of: UInt32(payloadSize), toByteOffset: 0x18, as: UInt32.self)
        message.storeBytes(of: UInt8(2), toByteOffset: 0x1c, as: UInt8.self)          // IndigoEventTypeTouch
        message.storeBytes(of: UInt32(0xB), toByteOffset: 0x20, as: UInt32.self)      // eventKind
        var timestamp = mach_absolute_time()
        memcpy(message + 0x24, &timestamp, 8)                                         // packed, unaligned
        memcpy(message + 0x30, contact.baseAddress!, touchSize)
        memcpy(message + 0x20 + payloadSize, message + 0x20, payloadSize)             // repeated contact
        message.storeBytes(of: UInt32(1), toByteOffset: 0x20 + payloadSize + 0x10, as: UInt32.self)
        message.storeBytes(of: UInt32(2), toByteOffset: 0x20 + payloadSize + 0x14, as: UInt32.self)
        return message
    }
}
