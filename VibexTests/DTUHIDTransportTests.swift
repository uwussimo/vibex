import Foundation
import Testing
import XPC
@testable import Vibex

@Suite struct DTUHIDTransportTests {
    @Test func `Xcode 27's CoreSimulator routes input through dtuhidd`() {
        #expect(DTUHIDTransport.isRequired(coreSimulatorVersion: "1174.21")) // Xcode 27.2, the crash report
        #expect(DTUHIDTransport.isRequired(coreSimulatorVersion: "1155.4"))
        #expect(DTUHIDTransport.isRequired(coreSimulatorVersion: "1155.10"))
        #expect(!DTUHIDTransport.isRequired(coreSimulatorVersion: "1155.3"))
        #expect(!DTUHIDTransport.isRequired(coreSimulatorVersion: "1051.55")) // Xcode 26
    }

    @Test func `a touch is one clamped contact with its phase`() throws {
        let message = DTUHIDTransport.touchMessage(x: 1.4, y: 0.25, phase: .position)
        #expect(String(cString: xpc_dictionary_get_string(message, "messageType")!) == "IndigoDigitizerEvent")
        #expect(String(cString: xpc_dictionary_get_string(message, "featureIdentifier")!) == DTUHIDTransport.serviceName)
        #expect(!xpc_dictionary_get_bool(message, "isBarrier"))
        let payload = try #require(xpc_dictionary_get_dictionary(message, "payload"))
        #expect(xpc_dictionary_get_uint64(payload, "eventType") == 1)
        #expect(xpc_dictionary_get_uint64(payload, "edge") == 0)
        let point = try #require(xpc_dictionary_get_dictionary(payload, "pointOne"))
        #expect(xpc_dictionary_get_double(point, "x") == 1)
        #expect(xpc_dictionary_get_double(point, "y") == 0.25)
    }

    @Test func `a key carries its usage and a nonzero state`() throws {
        for (down, state) in [(true, UInt64(1)), (false, UInt64(2))] {
            let message = DTUHIDTransport.keyMessage(usage: 0xE1, down: down)
            #expect(String(cString: xpc_dictionary_get_string(message, "messageType")!) == "IndigoKeyboardButtonEvent")
            let payload = try #require(xpc_dictionary_get_dictionary(message, "payload"))
            #expect(xpc_dictionary_get_uint64(payload, "usageCode") == 0xE1)
            #expect(xpc_dictionary_get_uint64(payload, "state") == state)
        }
    }

    @Test func `Mac key codes map to HID usages by position`() {
        #expect(MacKeyUsage.usage(forKeyCode: 0x00) == 0x04) // A
        #expect(MacKeyUsage.usage(forKeyCode: 0x06) == 0x1D) // Z
        #expect(MacKeyUsage.usage(forKeyCode: 0x1D) == 0x27) // 0
        #expect(MacKeyUsage.usage(forKeyCode: 0x24) == 0x28) // Return
        #expect(MacKeyUsage.usage(forKeyCode: 0x33) == 0x2A) // Delete
        #expect(MacKeyUsage.usage(forKeyCode: 0x7E) == 0x52) // Up
        #expect(MacKeyUsage.usage(forKeyCode: 0x3F) == nil)  // fn
        // Every usage is distinct, so no two keys type the same thing.
        let usages = (0...0x7F).compactMap { MacKeyUsage.usage(forKeyCode: UInt16($0)) }
        #expect(Set(usages).count == usages.count)
    }

    /// No dtuhidd on this Xcode: sends must fail quietly, never crash.
    @Test func `a device without dtuhidd drops input without crashing`() async throws {
        let transport = DTUHIDTransport(device: NSObject())
        transport.touch(x: 0.5, y: 0.5, phase: .start)
        transport.key(usage: 0x04, down: true)
        try await Task.sleep(for: .milliseconds(100))
    }
}

/// The crash on clicking the simulator: Xcode 26's builder returns NULL for a drag, and a NULL sent
/// to SimulatorKit kills the app. Every phase must build a message with the installed Xcode.
@Suite struct IndigoFingerMessageTests {
    @Test(arguments: [SimulatorInput.Phase.began, .moved, .ended])
    func `every finger phase builds a message`(phase: SimulatorInput.Phase) throws {
        guard let bridge = try? CoreSimulatorBridge.shared() else { return } // no Xcode on this Mac
        for second in [nil, CGPoint(x: 0.3, y: 0.7)] {
            let message = try #require(SimulatorInput.fingerMessage(bridge: bridge, CGPoint(x: 0.5, y: 0.5), second, phase: phase))
            free(message)
        }
    }
}
