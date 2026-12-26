import CoreGraphics

/// What identifies a display to the window server.
struct DisplayIdentity: Equatable {
    var vendor: UInt32
    var product: UInt32
    var serial: UInt32
    /// The path of the display's framebuffer in the I/O Registry, when known.
    var registryPath: String?
}

/// What identifies a monitor connection in the I/O Registry.
struct ConnectionIdentity: Equatable {
    var edidUUID: String
    var serial: UInt32?
    var registryPath: String
}

enum DisplayMatcher {
    /// Pairs displays with connections, best match first, using each connection once.
    /// - Returns: The index of the matching connection for each matched display index.
    static func match(_ displays: [DisplayIdentity], to connections: [ConnectionIdentity]) -> [Int: Int] {
        var candidates: [(score: Int, display: Int, connection: Int)] = []
        for (d, display) in displays.enumerated() {
            for (c, connection) in connections.enumerated() {
                let score = score(display, connection)
                if score > 0 { candidates.append((score, d, c)) }
            }
        }
        candidates.sort { ($1.score, $0.display, $0.connection) < ($0.score, $1.display, $1.connection) }

        var result: [Int: Int] = [:]
        var used: Set<Int> = []
        for candidate in candidates
        where result[candidate.display] == nil && !used.contains(candidate.connection) {
            result[candidate.display] = candidate.connection
            used.insert(candidate.connection)
        }
        return result
    }

    static func score(_ display: DisplayIdentity, _ connection: ConnectionIdentity) -> Int {
        var score = 0
        if let path = display.registryPath, path == connection.registryPath { score += 10 }
        if modelPrefix(display) == connection.edidUUID.prefix(8).uppercased() { score += 4 }
        if display.serial != 0, display.serial == connection.serial { score += 2 }
        // A serial number alone proves nothing: many monitors report 1 or 0x01010101.
        return score >= 4 ? score : 0
    }

    /// The first eight digits of an EDID UUID: the vendor, then the byte-swapped product.
    private static func modelPrefix(_ display: DisplayIdentity) -> String {
        let bytes = [
            display.vendor >> 8, display.vendor,
            display.product, display.product >> 8,
        ]
        return bytes.map {
            let hex = String($0 & 0xFF, radix: 16, uppercase: true)
            return hex.count == 1 ? "0" + hex : hex
        }.joined()
    }
}
