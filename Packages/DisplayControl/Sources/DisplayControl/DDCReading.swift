/// A brightness value as a monitor reports it over DDC/CI.
public struct DDCReading: Sendable, Equatable {
    public let current: UInt16
    public let maximum: UInt16

    public init(current: UInt16, maximum: UInt16) {
        self.current = current
        self.maximum = maximum
    }

    public var fraction: Double {
        min(Double(current) / Double(maximum), 1)
    }
}
