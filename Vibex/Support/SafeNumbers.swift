import Foundation

nonisolated extension Int {
    /// `Int(value)` traps on NaN, on infinity and on anything past Int's range. This clamps instead,
    /// with NaN as 0: for numbers from outside (MCP arguments, flow files, accessibility frames).
    init<F: BinaryFloatingPoint>(saturating value: F) {
        if value.isNaN {
            self = 0
        } else if value >= F(Int.max) {
            self = .max
        } else if value <= F(Int.min) {
            self = .min
        } else {
            self = Int(value)
        }
    }
}

nonisolated extension Double {
    /// Clamped into `range`, with NaN as the lower bound. For durations: `Duration.seconds(_:)` traps
    /// on non-finite values, and a huge one would loop or sleep forever.
    func clamped(to range: ClosedRange<Double>) -> Double {
        isNaN ? range.lowerBound : Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
