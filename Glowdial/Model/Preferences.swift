import DisplayControl
import Foundation

/// The settings that the app keeps.
enum Preferences {
    enum Key {
        static let shortcutTarget = "shortcutTarget"
        static let brightnessKeyTarget = "brightnessKeyTarget"
        static let usesBrightnessKeys = "brightnessKeysEnabled"
        static let usesCustomShortcuts = "customShortcutsEnabled"
        static let increaseShortcut = "increaseShortcut"
        static let decreaseShortcut = "decreaseShortcut"
        static let softwareBrightness = "softwareBrightness"
        static let changesWithAppearance = "changesWithAppearance"
        static let appearanceLevels = "appearanceLevels"
        static let settledAppearances = "settledAppearances"
        static let usesOneBrightness = "usesOneBrightness"
        static let oneBrightness = "oneBrightness"
        static let ignoredDisplays = "ignoredDisplays"
        static let allowsExtraDimming = "allowsExtraDimming"
        static let extraDimming = "extraDimming"
        static let displayNames = "displayNames"
        static let matchesDisplays = "matchesDisplays"
        static let matchedLevels = "matchedLevels"
        static let originalLevels = "originalLevels"
    }

    static var shortcutTarget: ShortcutTarget {
        UserDefaults.standard.string(forKey: Key.shortcutTarget).flatMap(ShortcutTarget.init) ?? .displayWithPointer
    }

    static var brightnessKeyTarget: ShortcutTarget {
        UserDefaults.standard.string(forKey: Key.brightnessKeyTarget).flatMap(ShortcutTarget.init) ?? .displayWithPointer
    }

    static var usesOneBrightness: Bool {
        get { UserDefaults.standard.bool(forKey: Key.usesOneBrightness) }
        set { UserDefaults.standard.set(newValue, forKey: Key.usesOneBrightness) }
    }

    /// The brightness that all displays have, or `nil` if it was never set.
    static var oneBrightness: Double? {
        get { UserDefaults.standard.object(forKey: Key.oneBrightness) as? Double }
        set { UserDefaults.standard.set(newValue, forKey: Key.oneBrightness) }
    }

    /// The identifiers of the displays that the app leaves alone.
    static var ignoredDisplays: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: Key.ignoredDisplays) ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: Key.ignoredDisplays) }
    }

    static var allowsExtraDimming: Bool {
        get { UserDefaults.standard.bool(forKey: Key.allowsExtraDimming) }
        set { UserDefaults.standard.set(newValue, forKey: Key.allowsExtraDimming) }
    }

    /// The brightness below 0 that each monitor has, by display. A monitor can't report it.
    static var extraDimming: [String: Double] {
        get { UserDefaults.standard.dictionary(forKey: Key.extraDimming) as? [String: Double] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Key.extraDimming) }
    }

    /// The names that the person gave to displays, by display.
    static var displayNames: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: Key.displayNames) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Key.displayNames) }
    }

    static var matchesDisplays: Bool {
        get { UserDefaults.standard.bool(forKey: Key.matchesDisplays) }
        set { UserDefaults.standard.set(newValue, forKey: Key.matchesDisplays) }
    }

    /// The scale of each display that doesn't use its full range, by display.
    static var matchedLevels: [String: BrightnessScale] {
        get {
            let saved = UserDefaults.standard.dictionary(forKey: Key.matchedLevels) as? [String: [String: Double]] ?? [:]
            return saved.mapValues { BrightnessScale(low: $0["low"] ?? 0, high: $0["high"] ?? 1) }
        }
        set {
            UserDefaults.standard.set(newValue.mapValues { ["low": $0.low, "high": $0.high] }, forKey: Key.matchedLevels)
        }
    }

    /// The level that each display had before the app first changed it, by display. It's saved, because
    /// the app doesn't put the levels back when the Mac restarts.
    static var originalLevels: [String: Double] {
        get { UserDefaults.standard.dictionary(forKey: Key.originalLevels) as? [String: Double] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Key.originalLevels) }
    }

    /// Deletes the brightness that the displays have now. The settings stay.
    static func removeCurrentBrightness() {
        for key in [Key.oneBrightness, Key.softwareBrightness, Key.extraDimming, Key.settledAppearances] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    static var usesBrightnessKeys: Bool {
        get { UserDefaults.standard.object(forKey: Key.usesBrightnessKeys) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Key.usesBrightnessKeys) }
    }

    static var usesCustomShortcuts: Bool {
        get { UserDefaults.standard.object(forKey: Key.usesCustomShortcuts) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Key.usesCustomShortcuts) }
    }

    static var changesWithAppearance: Bool {
        get { UserDefaults.standard.bool(forKey: Key.changesWithAppearance) }
        set { UserDefaults.standard.set(newValue, forKey: Key.changesWithAppearance) }
    }

    static var appearanceLevels: [String: [String: Double]] {
        get { UserDefaults.standard.dictionary(forKey: Key.appearanceLevels) as? [String: [String: Double]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Key.appearanceLevels) }
    }

    static var settledAppearances: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: Key.settledAppearances) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Key.settledAppearances) }
    }

    static func softwareBrightness(for uuid: String) -> Double {
        let saved = UserDefaults.standard.dictionary(forKey: Key.softwareBrightness)
        return saved?[uuid] as? Double ?? 1
    }

    static func setSoftwareBrightness(_ brightness: Double, for uuid: String) {
        var saved = UserDefaults.standard.dictionary(forKey: Key.softwareBrightness) ?? [:]
        saved[uuid] = brightness
        UserDefaults.standard.set(saved, forKey: Key.softwareBrightness)
    }
}
