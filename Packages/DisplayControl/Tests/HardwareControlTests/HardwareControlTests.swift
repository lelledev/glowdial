import DisplayControl
import Testing
@testable import HardwareControl

struct DDCMessageTests {
    @Test func writeMessageMatchesTheStandard() {
        // Set brightness to 50: checksum = 6E ^ 51 ^ 84 ^ 03 ^ 10 ^ 00 ^ 32
        #expect(DDCMessage.write(0x10, value: 50) == [0x84, 0x03, 0x10, 0x00, 0x32, 0x9A])
    }

    @Test func readMessageHasBothChecksums() {
        #expect(DDCMessage.read(0x10, includesHostAddress: true) == [0x82, 0x01, 0x10, 0xAC])
        #expect(DDCMessage.read(0x10, includesHostAddress: false) == [0x82, 0x01, 0x10, 0xFD])
    }

    @Test func parsesAReply() {
        let reply = reply(maximum: 100, current: 75)
        #expect(DDCMessage.parseReply(reply, for: 0x10) == DDCReading(current: 75, maximum: 100))
        #expect(DDCMessage.parseReply(reply, for: 0x10)?.fraction == 0.75)
    }

    @Test func parsesValuesAboveOneByte() {
        let reply = reply(maximum: 1000, current: 600)
        #expect(DDCMessage.parseReply(reply, for: 0x10) == DDCReading(current: 600, maximum: 1000))
    }

    @Test func rejectsBadReplies() {
        var corrupt = reply(maximum: 100, current: 75)
        corrupt[9] ^= 0x01
        #expect(DDCMessage.parseReply(corrupt, for: 0x10) == nil)
        #expect(DDCMessage.parseReply(reply(maximum: 100, current: 75, code: 0x12), for: 0x10) == nil)
        #expect(DDCMessage.parseReply(reply(maximum: 100, current: 75, error: 1), for: 0x10) == nil)
        #expect(DDCMessage.parseReply(reply(maximum: 0, current: 0), for: 0x10) == nil)
        #expect(DDCMessage.parseReply([], for: 0x10) == nil)
        #expect(DDCMessage.parseReply([UInt8](repeating: 0, count: 11), for: 0x10) == nil)
    }

    private func reply(maximum: UInt16, current: UInt16, code: UInt8 = 0x10, error: UInt8 = 0) -> [UInt8] {
        let bytes: [UInt8] = [
            0x6E, 0x88, 0x02, error, code, 0x00,
            UInt8(maximum >> 8), UInt8(maximum & 0xFF), UInt8(current >> 8), UInt8(current & 0xFF),
        ]
        return bytes + [bytes.reduce(0x50, ^)]
    }
}

struct DisplayMatcherTests {
    private let dell = DisplayIdentity(vendor: 0x10AC, product: 0xA02F, serial: 7)
    private let dellUUID = "10AC2FA0-0000-0000-081F-0104A53C2278"

    @Test func matchesByModel() {
        let connections = [
            ConnectionIdentity(edidUUID: "1E6D0777-0000-0000-0000-000000000000", serial: 7, registryPath: "a"),
            ConnectionIdentity(edidUUID: dellUUID, serial: nil, registryPath: "b"),
        ]
        #expect(DisplayMatcher.match([dell], to: connections) == [0: 1])
    }

    @Test func tellsIdenticalMonitorsApartByPath() {
        var left = dell, right = dell
        left.registryPath = "left"
        right.registryPath = "right"
        let connections = [
            ConnectionIdentity(edidUUID: dellUUID, serial: 7, registryPath: "right"),
            ConnectionIdentity(edidUUID: dellUUID, serial: 7, registryPath: "left"),
        ]
        #expect(DisplayMatcher.match([left, right], to: connections) == [0: 1, 1: 0])
    }

    @Test func usesEachConnectionOnce() {
        let connections = [ConnectionIdentity(edidUUID: dellUUID, serial: 7, registryPath: "a")]
        #expect(DisplayMatcher.match([dell, dell], to: connections) == [0: 0])
    }

    @Test func ignoresASerialNumberAlone() {
        let connections = [ConnectionIdentity(edidUUID: "", serial: 7, registryPath: "a")]
        #expect(DisplayMatcher.match([dell], to: connections).isEmpty)
    }
}
