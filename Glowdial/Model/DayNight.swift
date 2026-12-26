import AppKit

/// Whether macOS shows its light or its dark appearance.
enum Appearance: String {
    case light, dark

    static var current: Appearance {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }
}

/// Gives each display one brightness for the light appearance and one for the dark.
///
/// Brightness changes only when the appearance does, so a change made by hand lasts until then.
@Observable
final class DayNight {
    static let shared = DayNight()

    var isEnabled = Preferences.changesWithAppearance {
        didSet {
            Preferences.changesWithAppearance = isEnabled
            guard isEnabled else { return }
            addMissingLevels()
            apply(to: DisplayStore.shared.displays)
        }
    }

    /// The brightness for each appearance, by display. Displays that share one brightness have one entry.
    private var levels = Preferences.appearanceLevels {
        didSet { Preferences.appearanceLevels = levels }
    }

    /// The appearance that each display's brightness was last set in. It's saved, so that a
    /// switch that happens while the app is closed or the display is asleep isn't missed.
    @ObservationIgnored private var settled = Preferences.settledAppearances {
        didSet { Preferences.settledAppearances = settled }
    }

    @ObservationIgnored private var observation: NSKeyValueObservation?

    private init() {}

    func start() {
        observation = NSApp.observe(\.effectiveAppearance) { _, _ in
            MainActor.assumeIsolated { DayNight.shared.update() }
        }
    }

    /// Changes the displays that haven't followed the current appearance yet.
    func update() {
        guard isEnabled else { return }
        addMissingLevels()
        let current = Appearance.current.rawValue
        apply(to: DisplayStore.shared.displays.filter { settled[$0.uuid] != current })
    }

    /// Notes that a display accepted a new brightness.
    func didSetBrightness(of display: Display) {
        let current = Appearance.current.rawValue
        guard isEnabled, settled[display.uuid] != current else { return }
        settled[display.uuid] = current
    }

    func level(for display: Display, in appearance: Appearance) -> Double {
        let level = levels[key(for: display)]?[appearance.rawValue] ?? display.brightness
        // A level with extra dimming stays saved while extra dimming is off.
        return max(level, range(for: display).lowerBound)
    }

    func setLevel(_ level: Double, for display: Display, in appearance: Appearance) {
        levels[key(for: display), default: [:]][appearance.rawValue] = level
        if appearance == .current { DisplayStore.shared.setBrightness(level, of: display) }
    }

    /// The levels that a display can have.
    func range(for display: Display) -> ClosedRange<Double> {
        let store = DisplayStore.shared
        return store.usesOneBrightness ? store.sharedRange : store.range(of: display)
    }

    /// A display starts with its present brightness for both, so that nothing changes by surprise.
    private func addMissingLevels() {
        let displays = DisplayStore.shared.displays
        if DisplayStore.shared.usesOneBrightness {
            guard levels[Self.sharedKey] == nil, !displays.isEmpty else { return }
            // Start with the brightest of the levels that the displays had by themselves.
            var shared: [String: Double] = [:]
            for appearance in [Appearance.light, .dark] {
                shared[appearance.rawValue] = displays.map {
                    levels[$0.uuid]?[appearance.rawValue] ?? $0.brightness
                }.max()
            }
            levels[Self.sharedKey] = shared
            return
        }
        for display in displays where levels[display.uuid] == nil {
            levels[display.uuid] = [
                Appearance.light.rawValue: display.brightness,
                Appearance.dark.rawValue: display.brightness,
            ]
        }
    }

    private static let sharedKey = "all"

    private func key(for display: Display) -> String {
        DisplayStore.shared.usesOneBrightness ? Self.sharedKey : display.uuid
    }

    private func apply(to displays: [Display]) {
        for display in displays {
            DisplayStore.shared.setBrightness(level(for: display, in: .current), of: display)
        }
    }
}
