import Observation

/// Finds and installs new versions. Only Glowdial has one, because the App Store updates Glowdial Lite.
protocol Updater: AnyObject, Observable {
    /// Whether it looks for new versions by itself. Until the person decides, it doesn't.
    var checksAutomatically: Bool { get set }
    /// A new version that it found by itself, until the person looks at it.
    var newVersion: String? { get }
    /// Whether the app is quitting only to open again as the new version.
    var isRelaunching: Bool { get }

    func start()
    /// Looks for a new version now, and shows what it finds.
    func check()
}
