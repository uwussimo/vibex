import Darwin
import Foundation
import os
@preconcurrency import XPC

/// Touches and keys for Xcode 27's simulators.
///
/// From CoreSimulator 1155.4 the simulator runs `dtuhidd`, and once it's active it disconnects the
/// legacy Indigo touch and keyboard services that `SimDeviceLegacyHIDClient` talks to. Events sent
/// there are dropped, or take down SimulatorKit's HID monitor (a crash on clicking the simulator, seen
/// on Xcode 27.2) or the guest's backboardd. This sends them to `dtuhidd` over XPC instead, the way
/// idb's DTUHID transport does. Hardware buttons still go through Indigo, where they keep working.
nonisolated final class DTUHIDTransport: @unchecked Sendable {
    /// The CoreSimulator that introduced `dtuhidd` and turned the legacy services off.
    nonisolated static let firstCoreSimulatorVersion = "1155.4"
    nonisolated static let serviceName = "com.apple.coredevice.feature.remote.hid.digitizer"

    /// Whether the installed CoreSimulator routes input through `dtuhidd`.
    nonisolated static var isRequired: Bool {
        if let forced = ProcessInfo.processInfo.environment["VIBEX_HID_TRANSPORT"] { return forced == "dtuhid" }
        guard let simDevice = NSClassFromString("SimDevice"),
              let version = Bundle(for: simDevice).infoDictionary?["CFBundleVersion"] as? String
        else { return false }
        return isRequired(coreSimulatorVersion: version)
    }

    nonisolated static func isRequired(coreSimulatorVersion version: String) -> Bool {
        version.compare(firstCoreSimulatorVersion, options: .numeric) != .orderedAscending
    }

    /// Where a finger is in its touch: the daemon's `eventType`.
    enum TouchPhase: UInt64 {
        case start = 0
        case position = 1
        case end = 2
    }

    private typealias EndpointFromPort = @convention(c) (mach_port_t, UInt64, UInt64) -> xpc_object_t?
    private typealias EnableSimToHost = @convention(c) (xpc_connection_t) -> Void
    private typealias LookupFn = @convention(c) (AnyObject, Selector, NSString, AutoreleasingUnsafeMutablePointer<NSError?>?) -> mach_port_t

    nonisolated(unsafe) private let device: AnyObject
    private let queue = DispatchQueue(label: "com.yusuf.vibex.dtuhid", qos: .userInteractive)
    /// Only touched on `queue`.
    nonisolated(unsafe) private var connection: xpc_connection_t?
    nonisolated(unsafe) private var failedAt: Date?

    init(device: AnyObject) {
        self.device = device
    }

    deinit {
        if let connection { xpc_connection_cancel(connection) }
    }

    func touch(x: Double, y: Double, phase: TouchPhase) {
        send(Self.touchMessage(x: x, y: y, phase: phase))
    }

    /// A USB HID keyboard usage going down or up.
    func key(usage: UInt32, down: Bool) {
        send(Self.keyMessage(usage: usage, down: down))
    }

    // MARK: Messages

    /// `{messageType, isBarrier, featureIdentifier, payload}`, as `dtuhidd` decodes them.
    nonisolated static func envelope(_ type: String, payload: xpc_object_t, barrier: Bool = false) -> xpc_object_t {
        let message = xpc_dictionary_create(nil, nil, 0)
        xpc_dictionary_set_string(message, "messageType", type)
        xpc_dictionary_set_bool(message, "isBarrier", barrier)
        xpc_dictionary_set_string(message, "featureIdentifier", serviceName)
        xpc_dictionary_set_value(message, "payload", payload)
        return message
    }

    /// One finger at 0…1 ratios of the screen, from its top-left corner.
    nonisolated static func touchMessage(x: Double, y: Double, phase: TouchPhase) -> xpc_object_t {
        let point = xpc_dictionary_create(nil, nil, 0)
        xpc_dictionary_set_double(point, "x", min(max(x, 0), 1))
        xpc_dictionary_set_double(point, "y", min(max(y, 0), 1))
        let payload = xpc_dictionary_create(nil, nil, 0)
        xpc_dictionary_set_value(payload, "pointOne", point)
        xpc_dictionary_set_uint64(payload, "eventType", phase.rawValue)
        xpc_dictionary_set_uint64(payload, "edge", 0)
        xpc_dictionary_set_uint64(payload, "target", 0)
        return envelope("IndigoDigitizerEvent", payload: payload)
    }

    /// State 1 is down and 2 is up; 0 doesn't decode.
    nonisolated static func keyMessage(usage: UInt32, down: Bool) -> xpc_object_t {
        let payload = xpc_dictionary_create(nil, nil, 0)
        xpc_dictionary_set_uint64(payload, "usageCode", UInt64(usage))
        xpc_dictionary_set_uint64(payload, "state", down ? 1 : 2)
        return envelope("IndigoKeyboardButtonEvent", payload: payload)
    }

    // MARK: Connection

    private func send(_ message: xpc_object_t) {
        queue.async { [self] in
            guard let connection = connect() else { return }
            xpc_connection_send_message(connection, message)
        }
    }

    /// Opens the XPC connection to the device's `dtuhidd` the first time it's needed, and again after
    /// it drops (a reboot ends it). A failure waits a few seconds before trying again, so a device
    /// that isn't ready doesn't cost a lookup per mouse move.
    private func connect() -> xpc_connection_t? {
        if let connection { return connection }
        if let failedAt, Date().timeIntervalSince(failedAt) < 5 { return nil }
        guard let made = makeConnection() else {
            failedAt = Date()
            return nil
        }
        failedAt = nil
        connection = made
        return made
    }

    private func makeConnection() -> xpc_connection_t? {
        let selector = NSSelectorFromString("lookup:error:")
        guard let cls = object_getClass(device), let method = class_getInstanceMethod(cls, selector) else {
            Log.simulator.error("dtuhid: the device has no lookup:error:")
            return nil
        }
        let lookup = unsafeBitCast(method_getImplementation(method), to: LookupFn.self)
        var error: NSError?
        let port = lookup(device, selector, Self.serviceName as NSString, &error)
        guard port != MACH_PORT_NULL else {
            Log.simulator.error("dtuhid: lookup failed: \(error?.localizedDescription ?? "no port", privacy: .public)")
            return nil
        }
        let anywhere = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let endpointSymbol = dlsym(anywhere, "xpc_endpoint_create_mach_port_4sim"),
              let enableSymbol = dlsym(anywhere, "xpc_connection_enable_sim2host_4sim")
        else {
            Log.simulator.error("dtuhid: libxpc's simulator calls are missing")
            return nil
        }
        let endpointFromPort = unsafeBitCast(endpointSymbol, to: EndpointFromPort.self)
        let enableSimToHost = unsafeBitCast(enableSymbol, to: EnableSimToHost.self)
        guard let endpoint = endpointFromPort(port, 0, 0) else {
            Log.simulator.error("dtuhid: no endpoint for the port")
            return nil
        }
        let connection = xpc_connection_create_from_endpoint(endpoint)
        // Without this the daemon sees the peer connect but never receives a payload.
        enableSimToHost(connection)
        xpc_connection_set_target_queue(connection, queue)
        xpc_connection_set_event_handler(connection) { [weak self] event in
            guard xpc_get_type(event) == XPC_TYPE_ERROR, let self else { return }
            // Runs on `queue`: the next event opens a new connection.
            self.connection = nil
            Log.simulator.info("dtuhid: connection ended")
        }
        xpc_connection_resume(connection)
        Log.simulator.info("dtuhid: connected")
        return connection
    }
}
