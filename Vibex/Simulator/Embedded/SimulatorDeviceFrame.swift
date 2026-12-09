import AppKit
import QuartzCore

/// The iPhone drawn around the live screen, after the landing page's frame: a plum titanium rim with a
/// light line along it, a near-black bezel, the side buttons and the Dynamic Island. Vector layers, so
/// it stays sharp at any size; it looks the same in Light and Dark, like the real thing.
final class SimulatorDeviceFrame {
    /// Under the screen: the body, its shadow and the buttons.
    let back = CALayer()
    /// Over the screen: the Dynamic Island.
    let front = CALayer()
    /// The right side button, in the view's coordinates; clicking it locks the device.
    private(set) var sideButtonRect: CGRect = .zero
    private(set) var bodyRadius: CGFloat = 0

    private let body = CAShapeLayer()
    private let shine = CAShapeLayer()
    private let bezel = CAShapeLayer()
    private let sheen = CAShapeLayer()
    private let buttons = (0..<4).map { _ in CAShapeLayer() }
    private let island = CAShapeLayer()
    private let lens = CAShapeLayer()

    /// Sampled from web/public/assets/iphone.png.
    private enum Ink {
        static let titanium = CGColor(srgbRed: 0.47, green: 0.30, blue: 0.32, alpha: 1)
        static let titaniumEdge = CGColor(srgbRed: 0.37, green: 0.21, blue: 0.24, alpha: 1)
        static let shine = CGColor(srgbRed: 0.77, green: 0.63, blue: 0.65, alpha: 1)
        static let bezel = CGColor(srgbRed: 0.016, green: 0.024, blue: 0.098, alpha: 1)
        static let sheen = CGColor(srgbRed: 0.17, green: 0.22, blue: 0.32, alpha: 1)
        static let button = CGColor(srgbRed: 0.66, green: 0.51, blue: 0.53, alpha: 1)
        static let island = CGColor(srgbRed: 0.012, green: 0.016, blue: 0.06, alpha: 1)
        static let lens = CGColor(srgbRed: 0.07, green: 0.09, blue: 0.22, alpha: 1)
    }

    /// Top and bottom of each button as a fraction of the body's height: action, volume up and
    /// volume down on the left, the side button on the right.
    private static let buttonSpans: [(left: Bool, top: CGFloat, bottom: CGFloat)] = [
        (true, 0.206, 0.250), (true, 0.285, 0.355), (true, 0.380, 0.450), (false, 0.300, 0.435),
    ]

    init() {
        for layer in [back, front, body, shine, bezel, sheen, island, lens] + buttons {
            layer.actions = ["path": NSNull(), "frame": NSNull(), "bounds": NSNull(), "position": NSNull(),
                             "hidden": NSNull(), "shadowPath": NSNull(), "lineWidth": NSNull()]
        }
        for button in buttons {
            button.fillColor = Ink.button
            button.strokeColor = Ink.titaniumEdge
            button.lineWidth = 0.5
            back.addSublayer(button)
        }
        body.fillColor = Ink.titanium
        body.strokeColor = Ink.titaniumEdge
        body.lineWidth = 0.5
        body.shadowColor = CGColor(gray: 0, alpha: 1)
        body.shadowOpacity = 0.22
        body.shadowRadius = 18
        body.shadowOffset = CGSize(width: 0, height: 10)
        shine.fillColor = nil
        shine.strokeColor = Ink.shine
        bezel.fillColor = Ink.bezel
        sheen.fillColor = nil
        sheen.strokeColor = Ink.sheen
        island.fillColor = Ink.island
        lens.fillColor = Ink.lens
        back.addSublayer(body)
        back.addSublayer(shine)
        back.addSublayer(bezel)
        back.addSublayer(sheen)
        front.addSublayer(island)
        front.addSublayer(lens)
    }

    /// Lays the frame out around `screen` (view coordinates) with the screen's corner radius.
    func layout(screen: CGRect, bezel spec: SimulatorDisplayGeometry.Bezel, screenRadius: CGFloat, hasIsland: Bool) {
        let width = screen.width
        let bodyRect = SimulatorDisplayGeometry.bodyRect(screen: screen, bezel: spec)
        let side = bodyRect.minY.distance(to: screen.minY)
        let rim = max(1.5, (width * 0.015).rounded())
        bodyRadius = screenRadius + side

        body.path = CGPath(roundedRect: bodyRect, cornerWidth: bodyRadius, cornerHeight: bodyRadius, transform: nil)
        body.shadowPath = body.path
        // The light line runs along the middle of the titanium.
        let shineRect = bodyRect.insetBy(dx: rim * 0.45, dy: rim * 0.45)
        let shineRadius = bodyRadius - rim * 0.45
        shine.path = CGPath(roundedRect: shineRect, cornerWidth: shineRadius, cornerHeight: shineRadius, transform: nil)
        shine.lineWidth = max(0.75, rim * 0.32)
        let bezelRect = bodyRect.insetBy(dx: rim, dy: rim)
        let bezelRadius = bodyRadius - rim
        bezel.path = CGPath(roundedRect: bezelRect, cornerWidth: bezelRadius, cornerHeight: bezelRadius, transform: nil)
        // A faint blue sheen where the glass meets the frame.
        let sheenInset = max(0.5, rim * 0.2)
        sheen.path = CGPath(roundedRect: bezelRect.insetBy(dx: sheenInset, dy: sheenInset),
                            cornerWidth: bezelRadius - sheenInset, cornerHeight: bezelRadius - sheenInset, transform: nil)
        sheen.lineWidth = max(0.5, rim * 0.25)

        // Buttons tuck behind the body and stand out past it.
        let stand = max(1.5, (width * spec.buttons).rounded())
        for (layer, span) in zip(buttons, Self.buttonSpans) {
            let top = bodyRect.minY + bodyRect.height * span.top
            let height = bodyRect.height * (span.bottom - span.top)
            let rect = span.left
                ? CGRect(x: bodyRect.minX - stand, y: top, width: stand + rim, height: height)
                : CGRect(x: bodyRect.maxX - rim, y: top, width: stand + rim, height: height)
            layer.path = CGPath(roundedRect: rect, cornerWidth: stand * 0.8, cornerHeight: min(stand * 0.8, height / 2), transform: nil)
            if !span.left { sideButtonRect = rect.insetBy(dx: -4, dy: 0) }
        }

        island.isHidden = !hasIsland
        lens.isHidden = !hasIsland
        guard hasIsland else { return }
        let islandSize = CGSize(width: (width * 0.30).rounded(), height: (width * 0.085).rounded())
        let islandRect = CGRect(x: (screen.midX - islandSize.width / 2).rounded(), y: (screen.minY + width * 0.036).rounded(),
                                width: islandSize.width, height: islandSize.height)
        island.path = CGPath(roundedRect: islandRect, cornerWidth: islandSize.height / 2, cornerHeight: islandSize.height / 2, transform: nil)
        let lensSize = islandSize.height * 0.34
        let lensRect = CGRect(x: islandRect.maxX - islandSize.height / 2 - lensSize / 2, y: islandRect.midY - lensSize / 2, width: lensSize, height: lensSize)
        lens.path = CGPath(ellipseIn: lensRect, transform: nil)
    }

    /// iPhones with a Dynamic Island: the 14 Pro and Pro Max, every 15 and later, and the Air;
    /// not the 16e, which keeps the notch.
    nonisolated static func hasDynamicIsland(deviceName name: String) -> Bool {
        guard name.hasPrefix("iPhone") else { return false }
        if name.contains("16e") { return false }
        if name.contains("Air") { return true }
        let digits = name.drop(while: { !$0.isNumber }).prefix(while: \.isNumber)
        guard let model = Int(digits) else { return false }
        return model >= 15 || (model == 14 && name.contains("Pro"))
    }

    /// Only all-screen iPhones get the frame; an iPad or an iPhone SE shows its bare screen.
    nonisolated static func wantsFrame(deviceName name: String, screen: CGSize) -> Bool {
        name.hasPrefix("iPhone") && screen.width > 0 && screen.height / screen.width > 2
    }
}
