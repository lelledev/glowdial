import CoreGraphics
import DisplayControl

/// Changes the backlight with system functions that Apple doesn't document.
public struct SystemBacklight: Backlight {
    /// The monitors that take commands.
    private var monitors: [CGDirectDisplayID: MonitorConnection] = [:]

    public init() {}

    public func systemLevel(of id: CGDirectDisplayID) -> Double? {
        let symbols = SystemSymbols.shared
        guard symbols.canChangeBrightness?(id) == true, let get = symbols.getBrightness else { return nil }
        var value: Float = 0
        return get(id, &value) == 0 ? Double(value) : nil
    }

    public func setSystemLevel(_ level: Double, of id: CGDirectDisplayID) -> Bool {
        SystemSymbols.shared.setBrightness?(id, Float(level)) == 0
    }

    public mutating func findMonitors(
        _ displays: [CGDirectDisplayID], ignoring ignored: [CGDirectDisplayID]
    ) -> [CGDirectDisplayID: DDCReading] {
        monitors = [:]
        let external = displays + ignored
        let found = external.isEmpty ? [] : MonitorConnection.all()
        let matches = DisplayMatcher.match(external.map(identity), to: found.map(\.identity))

        var readings: [CGDirectDisplayID: DDCReading] = [:]
        for (display, connection) in matches where !ignored.contains(external[display]) {
            guard let reading = found[connection].readBrightness() else { continue }
            monitors[external[display]] = found[connection]
            readings[external[display]] = reading
        }
        return readings
    }

    public func readMonitor(_ id: CGDirectDisplayID) -> DDCReading? {
        monitors[id]?.readBrightness()
    }

    public func setMonitor(_ id: CGDirectDisplayID, to value: UInt16) -> Bool {
        monitors[id]?.writeBrightness(value) ?? false
    }

    /// The names of a display by language, such as `en_US`.
    public static func names(of id: CGDirectDisplayID) -> [String: String] {
        info(of: id)?["DisplayProductName"] as? [String: String] ?? [:]
    }

    private func identity(_ id: CGDirectDisplayID) -> DisplayIdentity {
        DisplayIdentity(
            vendor: CGDisplayVendorNumber(id),
            product: CGDisplayModelNumber(id),
            serial: CGDisplaySerialNumber(id),
            registryPath: Self.info(of: id)?["IODisplayLocation"] as? String
        )
    }

    private static func info(of id: CGDirectDisplayID) -> [String: Any]? {
        SystemSymbols.shared.createDisplayInfo?(id)?.takeRetainedValue() as? [String: Any]
    }
}
