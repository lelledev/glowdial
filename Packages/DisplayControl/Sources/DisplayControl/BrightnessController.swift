import CoreGraphics
import Foundation

/// How the app changes a display's brightness.
public enum ControlMethod: String, Sendable {
    /// Built-in and Apple displays, which macOS controls directly.
    case system
    /// Other monitors, which take commands over the video cable (DDC/CI).
    case monitor
    /// Displays that accept neither: the picture gets darker, the backlight doesn't.
    case software
}

public struct DisplayStatus: Sendable, Equatable {
    public let id: CGDirectDisplayID
    public let method: ControlMethod
    /// From 0 to 1, or `nil` when the display can't report it.
    public let brightness: Double?
}

/// Talks to the displays, one command at a time, away from the main thread.
///
/// Monitors need pauses of tens of milliseconds between messages. The actor has its
/// own queue so that those pauses never block Swift's shared thread pool.
public actor BrightnessController {
    /// Software dimming stops here, so that the screen never becomes unreadable.
    public static let softwareMinimum = 0.15

    private let queue = DispatchSerialQueue(label: "BrightnessController", qos: .userInitiated)
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    /// `nil` when the app can only make the picture darker.
    private var backlight: (any Backlight)?
    /// The monitors that take commands, with what each one reported when it was found.
    private var readings: [CGDirectDisplayID: DDCReading] = [:]

    /// Makes pictures darker in another way than with color tables.
    private let dimPicture: DimPicture?
    /// The color tables that displays had before the app made them darker.
    private var originalColors: [CGDirectDisplayID: ColorTable] = [:]
    /// The displays that have no other brightness than a darker picture.
    private var dimmedInSoftware: Set<CGDirectDisplayID> = []

    /// Gives a display a signal level of white from 0 to 1, where 1 is its own picture.
    public typealias DimPicture = @Sendable (_ id: CGDirectDisplayID, _ level: Double) -> Void

    /// - Parameters:
    ///   - makeBacklight: Without it, all displays are dimmed in software.
    ///   - dimPicture: For Macs on which color tables do nothing.
    public init(makeBacklight: (@Sendable () -> any Backlight)? = nil, dimPicture: DimPicture? = nil) {
        backlight = makeBacklight?()
        self.dimPicture = dimPicture
    }

    /// Finds out how each display can be controlled, and its current brightness.
    ///
    /// - Parameters:
    ///   - ignored: Other connected displays. They get no commands, but without them
    ///     a display could be paired with the connection of an ignored monitor of the same model.
    ///   - scales: The scales of displays that don't use their full range.
    public func inspect(
        _ displays: [CGDirectDisplayID], ignoring ignored: [CGDirectDisplayID] = [],
        scales: [CGDirectDisplayID: BrightnessScale] = [:]
    ) -> [DisplayStatus] {
        originalColors = originalColors.filter { displays.contains($0.key) || ignored.contains($0.key) }
        dimmedInSoftware = dimmedInSoftware.filter { displays.contains($0) || ignored.contains($0) }
        // These read `backlight`, so they have to be done before `findMonitors` changes it. Swift stops the
        // app when a value is read during its own change.
        let external = displays.filter { systemBrightness(of: $0) == nil }
        let ignoredExternal = ignored.filter { systemBrightness(of: $0) == nil }
        readings = backlight?.findMonitors(external, ignoring: ignoredExternal) ?? [:]
        for (id, reading) in readings where scales[id, default: .full].brightness(of: reading) > 0 {
            // Someone raised the backlight with the monitor's own buttons, so extra dimming is over.
            setPictureLevel(1, of: id)
        }
        for id in dimmedInSoftware where readings[id] != nil || systemBrightness(of: id) != nil {
            // The backlight does the work from now on, for example because the person turned on DDC/CI.
            dimmedInSoftware.remove(id)
            setPictureLevel(1, of: id)
        }

        return displays.map { id in
            let scale = scales[id, default: .full]
            return if let brightness = systemBrightness(of: id, scale: scale) {
                DisplayStatus(id: id, method: .system, brightness: brightness)
            } else if let reading = readings[id] {
                DisplayStatus(id: id, method: .monitor, brightness: scale.brightness(of: reading))
            } else {
                DisplayStatus(id: id, method: .software, brightness: nil)
            }
        }
    }

    /// The brightness of a display that macOS controls, or `nil` for other displays.
    public func systemBrightness(of id: CGDirectDisplayID, scale: BrightnessScale = .full) -> Double? {
        backlight?.systemLevel(of: id).map(scale.brightness(at:))
    }

    /// The display's own level now, without a scale, or `nil` for a display that can't report it.
    public func ownLevel(of id: CGDirectDisplayID) -> Double? {
        if let level = systemBrightness(of: id) { return level }
        guard let reading = readings[id] else { return nil }
        return (backlight?.readMonitor(id) ?? reading).fraction
    }

    /// - Parameter brightness: From 0 to 1. For monitors it can go down to `ExtraDimming.minimum`.
    @discardableResult
    public func setBrightness(
        _ brightness: Double, of id: CGDirectDisplayID, using method: ControlMethod, scale: BrightnessScale = .full
    ) -> Bool {
        let pictureLevel = ExtraDimming.pictureLevel(at: brightness)
        switch method {
        case .system:
            return backlight?.setSystemLevel(scale.level(at: brightness), of: id) ?? false
        case .monitor:
            setPictureLevel(pictureLevel, of: id)
            guard let backlight, let reading = readings[id] else { return false }
            return backlight.setMonitor(id, to: scale.value(at: brightness, maximum: reading.maximum))
        case .software:
            dimmedInSoftware.insert(id)
            return setPictureLevel(
                Self.softwareMinimum + scale.level(at: brightness) * (1 - Self.softwareMinimum), of: id
            )
        }
    }

    /// Makes the picture of a display darker, or gives it its own colors back at 1.
    @discardableResult
    private func setPictureLevel(_ level: Double, of id: CGDirectDisplayID) -> Bool {
        if let dimPicture {
            dimPicture(id, level)
            return true
        }
        guard level < 1 else {
            return originalColors.removeValue(forKey: id)?.apply(to: id, level: 1) ?? true
        }
        guard let original = originalColors[id] ?? ColorTable(of: id) else { return false }
        originalColors[id] = original
        return original.apply(to: id, level: level)
    }
}
