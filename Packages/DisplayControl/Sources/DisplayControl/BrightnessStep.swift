/// The steps that keyboard shortcuts move in: 16 from dark to bright, like macOS.
public enum BrightnessStep {
    public static let count = 16.0

    /// The next step up or down. A value between two steps moves to the nearest one in that direction.
    /// Below 0, the steps go on down to `minimum`.
    public static func next(from brightness: Double, up: Bool, minimum: Double = 0) -> Double {
        let position = brightness * count
        let tolerance = 0.05
        let step = up ? (position + tolerance).rounded(.down) + 1 : (position - tolerance).rounded(.up) - 1
        return min(max(step / count, minimum), 1)
    }
}
