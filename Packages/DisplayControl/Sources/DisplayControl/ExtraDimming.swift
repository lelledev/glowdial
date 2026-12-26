/// Dimming that goes on after a monitor's backlight has reached its lowest level.
///
/// It's not normal brightness: the picture gets darker, and the backlight stays the same. So it
/// has its own range below 0, and 0 to 1 always means the same backlight as without it.
public enum ExtraDimming {
    /// The brightness at which the picture is darkest. It's four steps of the brightness keys below 0.
    public static let minimum = -Double(steps) / BrightnessStep.count
    public static let steps = 4

    /// The signal level of white at the minimum, about an eighth of the light. The backlight is
    /// already low there, so this stays above `BrightnessController.softwareMinimum`.
    static let darkestPicture = 0.4

    /// The signal level of white for a brightness: 1 unless the brightness is below 0.
    static func pictureLevel(at brightness: Double) -> Double {
        let depth = min(max(brightness / minimum, 0), 1)
        return 1 - depth * (1 - darkestPicture)
    }
}
