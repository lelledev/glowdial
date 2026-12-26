import DisplayControl

/// Builds and parses the DDC/CI messages that read and write monitor settings.
enum DDCMessage {
    static let chipAddress: UInt32 = 0x37
    static let hostAddress: UInt8 = 0x51
    static let brightness: UInt8 = 0x10
    static let replyLength = 11

    /// The checksum seed for messages sent to the monitor: its 8-bit write address.
    private static let displaySeed: UInt8 = 0x6E
    /// The checksum seed for replies, as the DDC/CI standard defines it.
    private static let replySeed: UInt8 = 0x50

    /// - Parameter includesHostAddress: Whether the checksum covers the host address.
    ///   The standard says it does, but many monitors on Apple silicon only answer
    ///   reads when it doesn't, so callers try both.
    static func read(_ code: UInt8, includesHostAddress: Bool) -> [UInt8] {
        let seed = includesHostAddress ? displaySeed ^ hostAddress : displaySeed
        return withChecksum([0x82, 0x01, code], seed: seed)
    }

    static func write(_ code: UInt8, value: UInt16) -> [UInt8] {
        withChecksum(
            [0x84, 0x03, code, UInt8(value >> 8), UInt8(value & 0xFF)],
            seed: displaySeed ^ hostAddress
        )
    }

    static func parseReply(_ reply: [UInt8], for code: UInt8) -> DDCReading? {
        guard reply.count == replyLength,
              reply.dropLast().reduce(replySeed, ^) == reply[10],
              reply[2] == 0x02, // "VCP feature reply"
              reply[3] == 0x00, // no error
              reply[4] == code
        else { return nil }

        let maximum = UInt16(reply[6]) << 8 | UInt16(reply[7])
        let current = UInt16(reply[8]) << 8 | UInt16(reply[9])
        guard maximum > 0 else { return nil }
        return DDCReading(current: current, maximum: maximum)
    }

    private static func withChecksum(_ bytes: [UInt8], seed: UInt8) -> [UInt8] {
        bytes + [bytes.reduce(seed, ^)]
    }
}
