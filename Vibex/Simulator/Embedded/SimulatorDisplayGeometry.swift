import CoreGraphics

/// Where the device screen sits inside the view, and how view points map to screen ratios.
nonisolated enum SimulatorDisplayGeometry {
    /// The hardware drawn around a screen, in fractions of the screen's width: the bezel on every side,
    /// and how far the buttons stand out past it on the left and right.
    struct Bezel: Equatable, Sendable {
        let side: CGFloat
        let buttons: CGFloat

        static let none = Bezel(side: 0, buttons: 0)
        /// An all-screen iPhone, measured from the landing page's iPhone frame.
        static let iPhone = Bezel(side: 0.033, buttons: 0.009)

        /// The whole device, in the same units as `screen`.
        func deviceSize(screen: CGSize) -> CGSize {
            CGSize(width: screen.width * (1 + 2 * (side + buttons)), height: screen.height + 2 * side * screen.width)
        }
    }

    /// Aspect-fits `screen` (any unit) and its bezel into `container` (view coordinates), centered.
    /// Returns the screen's rect.
    static func fitRect(screen: CGSize, in container: CGRect, inset: CGFloat = 0, bezel: Bezel = .none) -> CGRect {
        let box = container.insetBy(dx: inset, dy: inset)
        let device = bezel.deviceSize(screen: screen)
        guard screen.width > 0, screen.height > 0, box.width > 0, box.height > 0 else { return .zero }
        let scale = min(box.width / device.width, box.height / device.height)
        let size = CGSize(width: (screen.width * scale).rounded(), height: (screen.height * scale).rounded())
        return CGRect(
            x: (box.midX - size.width / 2).rounded(),
            y: (box.midY - size.height / 2).rounded(),
            width: size.width,
            height: size.height
        )
    }

    /// The device body (bezel included, buttons not) around a screen rect from `fitRect`.
    static func bodyRect(screen rect: CGRect, bezel: Bezel) -> CGRect {
        let side = (rect.width * bezel.side).rounded()
        return rect.insetBy(dx: -side, dy: -side)
    }

    /// 0…1 ratio from the top-left of the screen for a point in a top-left-origin (flipped) view.
    static func ratio(for point: CGPoint, in rect: CGRect) -> CGPoint {
        guard rect.width > 0, rect.height > 0 else { return .zero }
        return CGPoint(
            x: min(max((point.x - rect.minX) / rect.width, 0), 1),
            y: min(max((point.y - rect.minY) / rect.height, 0), 1)
        )
    }

    /// Column width that shows the device at full height.
    static func preferredWidth(screen: CGSize, height: CGFloat, gutter: CGFloat, minimum: CGFloat, bezel: Bezel = .none) -> CGFloat {
        let device = bezel.deviceSize(screen: screen)
        guard device.height > 0, height > 0 else { return minimum }
        return max(minimum, (height * device.width / device.height + gutter * 2).rounded())
    }

    /// Two fingers `gap` apart either side of `center`, turned by `angle` radians: a pinch or a twist.
    static func fingers(center: CGPoint, gap: CGFloat, angle: CGFloat) -> (CGPoint, CGPoint) {
        let dx = gap * cos(angle), dy = gap * sin(angle)
        return (CGPoint(x: center.x - dx, y: center.y - dy), CGPoint(x: center.x + dx, y: center.y + dy))
    }
}
