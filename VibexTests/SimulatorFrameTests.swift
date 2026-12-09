import AppKit
import Testing
@testable import Vibex

@Suite struct SimulatorFrameTests {
    @Test func framedFitLeavesRoomForBezelAndButtons() {
        let screen = CGSize(width: 1320, height: 2868)
        let box = CGRect(x: 0, y: 0, width: 600, height: 1000)
        let rect = SimulatorDisplayGeometry.fitRect(screen: screen, in: box, inset: 8, bezel: .iPhone)
        let body = SimulatorDisplayGeometry.bodyRect(screen: rect, bezel: .iPhone)
        // Height-bound: the body fills the inset box's height and stays inside it (to a rounding point).
        #expect(body.minY >= 7 && body.maxY <= 993)
        #expect(abs(body.height - 984) <= 2)
        #expect(abs(rect.midX - 300) <= 1)
        // A bare fit is taller than a framed one.
        #expect(SimulatorDisplayGeometry.fitRect(screen: screen, in: box, inset: 8).height > rect.height)
    }

    @Test func preferredWidthIncludesTheFrame() {
        let screen = CGSize(width: 1206, height: 2622)
        let bare = SimulatorDisplayGeometry.preferredWidth(screen: screen, height: 900, gutter: 8, minimum: 280)
        let framed = SimulatorDisplayGeometry.preferredWidth(screen: screen, height: 900, gutter: 8, minimum: 280, bezel: .iPhone)
        #expect(framed > bare)
    }

    @Test func pinchFingersAreSymmetric() {
        let (a, b) = SimulatorDisplayGeometry.fingers(center: CGPoint(x: 100, y: 200), gap: 30, angle: 0)
        #expect(a == CGPoint(x: 70, y: 200))
        #expect(b == CGPoint(x: 130, y: 200))
    }

    @Test func dynamicIsland() {
        #expect(SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone 17 Pro Max"))
        #expect(SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone 15"))
        #expect(SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone 14 Pro"))
        #expect(SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone Air"))
        #expect(!SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone 14"))
        #expect(!SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPhone 16e"))
        #expect(!SimulatorDeviceFrame.hasDynamicIsland(deviceName: "iPad Pro 13-inch (M5)"))
    }

    @Test func framesOnlyAllScreenPhones() {
        #expect(SimulatorDeviceFrame.wantsFrame(deviceName: "iPhone 17", screen: CGSize(width: 1206, height: 2622)))
        #expect(!SimulatorDeviceFrame.wantsFrame(deviceName: "iPhone SE (3rd generation)", screen: CGSize(width: 750, height: 1334)))
        #expect(!SimulatorDeviceFrame.wantsFrame(deviceName: "iPad Air 11-inch (M3)", screen: CGSize(width: 1640, height: 2360)))
    }

    @Test func modifierKeysTellLeftFromRight() throws {
        // Left shift down: its device bit is set.
        let (left, leftDown) = try #require(HIDKeyboard.modifierChange(keyCode: 56, flags: 0x20102))
        #expect(left.usage == 0xE1 && leftDown)
        // Right shift released while left is still held: the right bit is clear, so it's up.
        let (right, rightDown) = try #require(HIDKeyboard.modifierChange(keyCode: 60, flags: 0x20102))
        #expect(right.usage == 0xE5 && !rightDown)
        // Command is the Mac's.
        #expect(HIDKeyboard.modifierChange(keyCode: 55, flags: 0x100108) == nil)
    }

    /// Renders the framed display to a PNG when VIBEX_FRAME_PREVIEW names a path, to look at the frame.
    @MainActor @Test func framePreview() throws {
        guard let path = ProcessInfo.processInfo.environment["VIBEX_FRAME_PREVIEW"] else { return }
        let view = SimulatorDisplayView(frame: CGRect(x: 0, y: 0, width: 520, height: 960))
        view.deviceName = "iPhone 17 Pro Max"
        let surface = try #require(IOSurface(properties: [.width: 1320, .height: 2868, .bytesPerElement: 4, .pixelFormat: 0x42475241]))
        view.setSurface(surface)
        view.layout()
        let scale: CGFloat = 2
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(520 * scale), pixelsHigh: Int(960 * scale), bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let context = try #require(NSGraphicsContext(bitmapImageRep: rep)).cgContext
        context.setFillColor(CGColor(srgbRed: 0.96, green: 0.95, blue: 0.93, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 520 * scale, height: 960 * scale))
        context.scaleBy(x: scale, y: scale)
        // The view is flipped: draw its layer tree top-down.
        context.translateBy(x: 0, y: 960)
        context.scaleBy(x: 1, y: -1)
        try #require(view.layer).render(in: context)
        try #require(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path))
    }
}
