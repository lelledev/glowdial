/// Displays that change together and keep the difference between them.
///
/// The group's brightness is that of its brightest display. A display that reaches the
/// bottom waits there, and gets its difference back when the group becomes brighter.
///
/// Extra dimming, below 0, starts only when the whole group is at 0. Until then, a display that
/// already had extra dimming keeps it.
public struct BrightnessGroup: Sendable, Equatable {
    private let offsets: [Double]
    /// The brightness of each display when the group is at 0.
    private let floors: [Double]

    /// - Parameter levels: The brightness of each display before the group changes.
    public init(levels: [Double]) {
        let brightest = levels.max() ?? 0
        offsets = levels.map { $0 - brightest }
        floors = levels.map { min($0, 0) - min(brightest, 0) }
    }

    /// The brightness of each display, in the original order, when the group is at `brightness`.
    /// It can be lower than a display can go.
    public func levels(at brightness: Double) -> [Double] {
        zip(offsets, floors).map { offset, floor in
            brightness < 0 ? brightness + floor : min(max(brightness + offset, floor), 1)
        }
    }
}
