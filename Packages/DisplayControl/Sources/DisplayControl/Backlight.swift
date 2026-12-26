import CoreGraphics

/// Changes the backlight of displays, which macOS has no public API for.
///
/// `HardwareControl` has the one that Glowdial uses. Glowdial Lite has none, because apps in the
/// Mac App Store can use only public APIs.
public protocol Backlight {
    /// The level of a built-in or Apple display, from 0 to 1, or `nil` for other displays.
    func systemLevel(of id: CGDirectDisplayID) -> Double?
    func setSystemLevel(_ level: Double, of id: CGDirectDisplayID) -> Bool

    /// Finds the monitors that take commands, with what each one reports.
    ///
    /// - Parameter ignored: Other connected monitors. They get no commands, but without them
    ///   a display could be paired with the connection of an ignored monitor of the same model.
    mutating func findMonitors(
        _ displays: [CGDirectDisplayID], ignoring ignored: [CGDirectDisplayID]
    ) -> [CGDirectDisplayID: DDCReading]
    func readMonitor(_ id: CGDirectDisplayID) -> DDCReading?
    func setMonitor(_ id: CGDirectDisplayID, to value: UInt16) -> Bool
}
