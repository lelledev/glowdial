import CoreGraphics
import DisplayControl
#if !LITE
import HardwareControl
#endif

/// The differences between Glowdial and Glowdial Lite, the version for the Mac App Store.
///
/// Apps there can use only public APIs, and macOS has none for the backlight. So Glowdial Lite
/// doesn't contain `HardwareControl`, and dims every display in software. It doesn't update itself either.
enum Edition {
    #if LITE
    static let isLite = true
    static let name = "Glowdial Lite"
    static let makeBacklight: (@Sendable () -> any Backlight)? = nil
    static let updater: (any Updater)? = nil

    static func displayNames(of id: CGDirectDisplayID) -> [String: String] { [:] }
    #else
    static let isLite = false
    static let name = "Glowdial"
    static let makeBacklight: (@Sendable () -> any Backlight)? = { SystemBacklight() }
    static let updater: (any Updater)? = SparkleUpdater()

    /// The names of a display by language. macOS has no public API for the ones that mirror another display.
    static func displayNames(of id: CGDirectDisplayID) -> [String: String] { SystemBacklight.names(of: id) }
    #endif
}
