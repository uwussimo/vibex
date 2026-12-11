import AppKit
import Darwin
import os

/// Objective-C views of the private CoreSimulator / SimulatorKit objects we talk to. The objects are
/// remoting proxies, so they are messaged through these protocols with `unsafeBitCast`, never typed.
@objc protocol SimDisplayRenderableProxy {
    @objc(framebufferSurface) var framebufferSurface: AnyObject? { get }
    @objc(maskedFramebufferSurface) var maskedFramebufferSurface: AnyObject? { get }
    @objc(ioSurface) var ioSurface: AnyObject? { get }
    @objc(state) var state: AnyObject? { get }
    @objc(displaySize) var displaySize: CGSize { get }
    @objc(registerCallbackWithUUID:ioSurfacesChangeCallback:)
    func registerSurfaces(uuid: UUID, callback: @escaping (AnyObject?) -> Void)
    @objc(registerCallbackWithUUID:damageRectanglesCallback:)
    func registerDamage(uuid: UUID, callback: @escaping ([NSValue]?) -> Void)
    @objc(unregisterIOSurfacesChangeCallbackWithUUID:) func unregisterSurfaces(uuid: UUID)
    @objc(unregisterDamageRectanglesCallbackWithUUID:) func unregisterDamage(uuid: UUID)
    @objc(registerScreenCallbacksWithUUID:callbackQueue:frameCallback:surfacesChangedCallback:propertiesChangedCallback:)
    func registerScreen(
        uuid: UUID,
        queue: DispatchQueue,
        frame: @escaping () -> Void,
        surfaces: @escaping (AnyObject?, AnyObject?) -> Void,
        properties: @escaping (AnyObject?) -> Void
    )
    @objc(unregisterScreenCallbacksWithUUID:) func unregisterScreen(uuid: UUID)
}

@objc protocol SimDisplayDescriptorStateProxy {
    @objc(displayClass) var displayClass: UInt16 { get }
}

@objc protocol SimHIDClientProxy {
    @objc(sendWithMessage:freeWhenDone:completionQueue:completion:)
    func send(message: UnsafeMutableRawPointer, freeWhenDone: Bool, completionQueue: DispatchQueue, completion: @escaping (Error?) -> Void)
}

enum CoreSimulatorError: Error, LocalizedError {
    case frameworkMissing(String)
    case classMissing(String)
    case symbolMissing(String)
    case serviceContextUnavailable
    case deviceNotFound(String)
    case noMainDisplay
    case hidClientFailed
    /// The private display API changed shape: this Xcode is newer than Vibex knows.
    case unsupportedXcode(String)

    var errorDescription: String? {
        switch self {
        case let .frameworkMissing(name): String(localized: "Could not load \(name). Vibex needs Xcode with an iOS simulator runtime (found: \(Toolchain.developerDir)).")
        case let .classMissing(name): "CoreSimulator class \(name) not found"
        case let .symbolMissing(name): "SimulatorKit symbol \(name) not found"
        case .serviceContextUnavailable: "CoreSimulator service unavailable"
        case let .deviceNotFound(udid): "Simulator \(udid) not found"
        case .noMainDisplay: String(localized: "The simulator has no main display yet")
        case .hidClientFailed: String(localized: "Could not open the simulator's input channel")
        case let .unsupportedXcode(missing): String(localized: "This Xcode's simulator works differently from what Vibex knows (\(missing) is missing). Check for a Vibex update.")
        }
    }
}

/// Loads Xcode's private CoreSimulator and SimulatorKit frameworks and hands out the handful of objects
/// Vibex needs: devices, their main display, an input client, and the Indigo HID message builders.
/// This is the same machinery Simulator.app and idb use; nothing here needs Simulator.app running.
final class CoreSimulatorBridge {
    // Every builder may return NULL (an argument it doesn't accept, or a changed prototype in a new
    // Xcode). Declared optional so a NULL is caught here, never sent: SimulatorKit dereferences it on
    // its HID queue and the whole app crashes.
    /// `(point, second point or nil, target, NSEventType, NSSize the points are divided by, edge)`.
    typealias MouseMessageFn = @convention(c) (UnsafeMutablePointer<CGPoint>?, UnsafeMutablePointer<CGPoint>?, UInt32, UInt, CGSize, UInt32) -> UnsafeMutableRawPointer?
    typealias KeyboardMessageFn = @convention(c) (AnyObject) -> UnsafeMutableRawPointer?
    typealias ButtonMessageFn = @convention(c) (Int32, Int32, Int32) -> UnsafeMutableRawPointer?
    typealias KeyboardArbitraryFn = @convention(c) (Int32, Int32) -> UnsafeMutableRawPointer?

    static var developerDir: String { Toolchain.developerDir }

    nonisolated(unsafe) private static var cached: Result<CoreSimulatorBridge, Error>?

    /// Only success is kept: a failure (Xcode still installing, CoreSimulator's service not up yet)
    /// is tried again on the next call instead of lasting until Vibex quits.
    static func shared() throws -> CoreSimulatorBridge {
        if let cached { return try cached.get() }
        let bridge = try CoreSimulatorBridge()
        cached = .success(bridge)
        return bridge
    }

    let mouseMessage: MouseMessageFn
    let keyboardMessage: KeyboardMessageFn
    let buttonMessage: ButtonMessageFn
    let keyboardArbitrary: KeyboardArbitraryFn

    private let deviceSet: AnyObject
    private let hidClientClass: AnyClass
    private let renderableProtocol: Protocol

    private init() throws {
        let coreSimulator = "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulator"
        guard dlopen(coreSimulator, RTLD_NOW) != nil else { throw CoreSimulatorError.frameworkMissing("CoreSimulator") }
        let simulatorKitPath = "\(Self.developerDir)/Library/PrivateFrameworks/SimulatorKit.framework/SimulatorKit"
        guard let simulatorKit = dlopen(simulatorKitPath, RTLD_NOW) else { throw CoreSimulatorError.frameworkMissing("SimulatorKit") }

        func symbol<T>(_ name: String, as type: T.Type) throws -> T {
            guard let address = dlsym(simulatorKit, name) else { throw CoreSimulatorError.symbolMissing(name) }
            return unsafeBitCast(address, to: type)
        }
        mouseMessage = try symbol("IndigoHIDMessageForMouseNSEvent", as: MouseMessageFn.self)
        keyboardMessage = try symbol("IndigoHIDMessageForKeyboardNSEvent", as: KeyboardMessageFn.self)
        buttonMessage = try symbol("IndigoHIDMessageForButton", as: ButtonMessageFn.self)
        keyboardArbitrary = try symbol("IndigoHIDMessageForKeyboardArbitrary", as: KeyboardArbitraryFn.self)

        guard let contextClass = NSClassFromString("SimServiceContext") else { throw CoreSimulatorError.classMissing("SimServiceContext") }
        // Both take an NSError** last: PrivateAPI.send passes NULL for it, never a stray register.
        guard let context = PrivateAPI.send(contextClass as AnyObject, "sharedServiceContextForDeveloperDir:error:", Self.developerDir as NSString),
              let set = PrivateAPI.send(context, "defaultDeviceSetWithError:")
        else { throw CoreSimulatorError.serviceContextUnavailable }
        deviceSet = set

        guard let hidClass = NSClassFromString("SimulatorKit.SimDeviceLegacyHIDClient") ?? NSClassFromString("SimDeviceLegacyHIDClient") else {
            throw CoreSimulatorError.classMissing("SimDeviceLegacyHIDClient")
        }
        hidClientClass = hidClass
        guard let proto = NSProtocolFromString("SimDisplayIOSurfaceRenderable") else { throw CoreSimulatorError.classMissing("SimDisplayIOSurfaceRenderable") }
        renderableProtocol = proto
        Log.simulator.info("CoreSimulator bridge ready")
    }

    // MARK: - Devices

    /// CoreSimulator's device proxy is safe to use from any thread; the accessibility reader needs it off main.
    nonisolated struct Device: @unchecked Sendable {
        nonisolated(unsafe) let object: AnyObject
        let udid: String
        let name: String
        /// Pixels.
        let screenSize: CGSize
        let screenScale: CGFloat

        /// CoreSimulator state: 3 is booted.
        var isBooted: Bool { (PrivateAPI.value(object, "state") as? NSNumber)?.uint64Value == 3 }
    }

    func device(udid: String) throws -> Device {
        let devices = PrivateAPI.value(deviceSet, "devices") as? [AnyObject] ?? []
        guard let object = devices.first(where: { (PrivateAPI.value($0, "UDID") as? UUID)?.uuidString == udid }) else {
            throw CoreSimulatorError.deviceNotFound(udid)
        }
        let type = PrivateAPI.value(object, "deviceType") as AnyObject?
        let size = Self.screenSize(PrivateAPI.value(type, "mainScreenSize"))
        let scale = Self.screenScale(PrivateAPI.value(type, "mainScreenScale"))
        return Device(object: object, udid: udid, name: PrivateAPI.value(object, "name") as? String ?? udid, screenSize: size, screenScale: scale)
    }

    /// The device type's screen in pixels; an iPhone's when it is missing or not a real size, since
    /// the display view divides by it.
    nonisolated static func screenSize(_ value: Any?) -> CGSize {
        guard let size = (value as? NSValue)?.sizeValue, size.width.isFinite, size.height.isFinite,
              size.width >= 1, size.height >= 1
        else { return CGSize(width: 1179, height: 2556) }
        return size
    }

    nonisolated static func screenScale(_ value: Any?) -> CGFloat {
        guard let scale = (value as? NSNumber)?.doubleValue, scale.isFinite, scale >= 1 else { return 3 }
        return CGFloat(scale)
    }

    /// The renderable for the device's main display (display class 0), once the booted device has one.
    func mainDisplay(of device: Device) throws -> SimDisplayRenderableProxy {
        guard let io = PrivateAPI.value(device.object, "io") as AnyObject?,
              let ports = PrivateAPI.send(io, "ioPorts") as? [AnyObject]
        else { throw CoreSimulatorError.noMainDisplay }
        for port in ports {
            guard let descriptor = PrivateAPI.send(port, "descriptor"), descriptor.conforms(to: renderableProtocol),
                  let state = PrivateAPI.send(descriptor, "state"), PrivateAPI.responds(state, to: "displayClass")
            else { continue }
            let displayClass = unsafeBitCast(state, to: SimDisplayDescriptorStateProxy.self).displayClass
            if displayClass == 0 {
                if let missing = SimulatorFramebuffer.missingSelector(in: descriptor) {
                    throw CoreSimulatorError.unsupportedXcode(missing)
                }
                return unsafeBitCast(descriptor, to: SimDisplayRenderableProxy.self)
            }
        }
        throw CoreSimulatorError.noMainDisplay
    }

    func makeHIDClient(for device: Device) throws -> SimHIDClientProxy {
        guard let allocated = (hidClientClass as AnyObject).perform(NSSelectorFromString("alloc"))?.takeUnretainedValue(),
              let client = allocated.perform(NSSelectorFromString("initWithDevice:error:"), with: device.object, with: nil)?.takeRetainedValue()
        else { throw CoreSimulatorError.hidClientFailed }
        return unsafeBitCast(client, to: SimHIDClientProxy.self)
    }
}
