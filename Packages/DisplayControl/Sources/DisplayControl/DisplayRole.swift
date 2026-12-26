import CoreGraphics
import Foundation

/// How macOS uses a display.
public enum DisplayRole: Sendable, Equatable {
    /// The display with the menu bar and the Dock, as set in System Settings.
    case main
    /// A display with its own part of the desktop.
    case extended
    /// A display that shows the same picture as another one.
    case mirror(of: CGDirectDisplayID)

    public init(of id: CGDirectDisplayID) {
        self.init(mirrored: CGDisplayMirrorsDisplay(id), isMain: CGDisplayIsMain(id) != 0)
    }

    /// - Parameter mirrored: The display that this one mirrors, or `kCGNullDirectDisplay`.
    init(mirrored: CGDirectDisplayID, isMain: Bool) {
        // Every display that mirrors the main one can count as main, so this comes first.
        if mirrored != kCGNullDirectDisplay {
            self = .mirror(of: mirrored)
        } else {
            self = isMain ? .main : .extended
        }
    }
}

/// A display that mirrors another one. `NSScreen.screens` leaves these out.
public struct MirroringDisplay: Sendable, Equatable {
    public let id: CGDirectDisplayID
    /// The name in the language of the system, or `nil` when macOS doesn't know it.
    public let name: String?

    /// - Parameter names: The names of a display by language, such as `en_US`.
    public static func all(names: (CGDirectDisplayID) -> [String: String]) -> [MirroringDisplay] {
        var ids = [CGDirectDisplayID](repeating: kCGNullDirectDisplay, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count))
            .filter { CGDisplayMirrorsDisplay($0) != kCGNullDirectDisplay }
            .map { MirroringDisplay(id: $0, name: preferredName(in: names($0))) }
    }

    static func preferredName(in names: [String: String], languages: [String] = Locale.preferredLanguages) -> String? {
        let language = Bundle.preferredLocalizations(from: names.keys.sorted(), forPreferences: languages).first
        return language.flatMap { names[$0] } ?? names["en_US"] ?? names.values.min()
    }
}
