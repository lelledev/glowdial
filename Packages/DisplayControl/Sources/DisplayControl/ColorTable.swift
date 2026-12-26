import CoreGraphics

/// The color tables of a display, which hold its color calibration.
struct ColorTable {
    private var red: [CGGammaValue]
    private var green: [CGGammaValue]
    private var blue: [CGGammaValue]

    /// Reads the tables that a display uses now.
    init?(of id: CGDirectDisplayID) {
        let capacity = CGDisplayGammaTableCapacity(id)
        guard capacity > 0 else { return nil }
        let empty = [CGGammaValue](repeating: 0, count: Int(capacity))
        (red, green, blue) = (empty, empty, empty)
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(id, capacity, &red, &green, &blue, &count) == .success, count > 0 else {
            return nil
        }
        red.removeLast(red.count - Int(count))
        green.removeLast(green.count - Int(count))
        blue.removeLast(blue.count - Int(count))
    }

    /// Gives a display these tables, made darker by `level`. The calibration stays the same.
    func apply(to id: CGDirectDisplayID, level: Double) -> Bool {
        let scale = CGGammaValue(level)
        return CGSetDisplayTransferByTable(
            id, UInt32(red.count), red.map { $0 * scale }, green.map { $0 * scale }, blue.map { $0 * scale }
        ) == .success
    }
}
