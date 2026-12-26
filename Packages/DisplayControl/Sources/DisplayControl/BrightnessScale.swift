/// The part of a display's own range that its brightness from 0 to 1 covers.
///
/// Two displays at the same level rarely look equally bright. With a scale for each, 0 and 1 stand
/// for levels that look the same, and so does everything between them.
public struct BrightnessScale: Sendable, Equatable {
    /// The display's own range, unchanged.
    public static let full = BrightnessScale(low: 0, high: 1)
    /// The ends stay this far apart, so that the slider always does something.
    public static let minimumLength = 0.1

    /// The display's own level at 0.
    public private(set) var low: Double
    /// The display's own level at 1.
    public private(set) var high: Double

    /// - Parameters:
    ///   - low: From 0 to 1. If `high` is too close, `high` moves up.
    ///   - high: From 0 to 1.
    public init(low: Double, high: Double) {
        self.low = min(max(low, 0), 1 - Self.minimumLength)
        self.high = min(max(high, self.low + Self.minimumLength), 1)
    }

    /// Moves one end. It stops before it reaches the other one.
    public func setting(_ end: End, to level: Double) -> BrightnessScale {
        switch end {
        case .low: BrightnessScale(low: min(level, high - Self.minimumLength), high: high)
        case .high: BrightnessScale(low: low, high: max(level, low + Self.minimumLength))
        }
    }

    public enum End: Sendable {
        case low, high

        /// The brightness that this end stands for.
        public var brightness: Double { self == .low ? 0 : 1 }
    }

    /// The display's own level for a brightness from 0 to 1.
    public func level(at brightness: Double) -> Double {
        low + min(max(brightness, 0), 1) * (high - low)
    }

    /// The brightness for a level of the display. Levels outside the scale count as its nearest end.
    public func brightness(at level: Double) -> Double {
        min(max((level - low) / (high - low), 0), 1)
    }

    /// The brightness that a monitor reports. Monitors have whole levels, so the ones that stand for
    /// 0 and 1 give exactly that.
    func brightness(of reading: DDCReading) -> Double {
        if reading.current <= value(at: 0, maximum: reading.maximum) { return 0 }
        if reading.current >= value(at: 1, maximum: reading.maximum) { return 1 }
        return brightness(at: reading.fraction)
    }

    /// The value to send to a monitor.
    func value(at brightness: Double, maximum: UInt16) -> UInt16 {
        UInt16((level(at: brightness) * Double(maximum)).rounded())
    }
}
