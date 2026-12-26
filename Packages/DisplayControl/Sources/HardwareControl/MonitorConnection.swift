import DisplayControl
import Foundation
import IOKit

/// One external monitor's control channel.
struct MonitorConnection {
    let identity: ConnectionIdentity
    private let service: CFTypeRef

    func readBrightness() -> DDCReading? {
        guard let write = SystemSymbols.shared.writeI2C, let read = SystemSymbols.shared.readI2C else { return nil }

        for attempt in 0..<6 {
            var request = DDCMessage.read(DDCMessage.brightness, includesHostAddress: attempt % 2 == 1)
            usleep(10_000)
            guard write(
                service, DDCMessage.chipAddress, UInt32(DDCMessage.hostAddress), &request, UInt32(request.count)
            ) == kIOReturnSuccess else { continue }

            // The standard gives the monitor 40 ms to prepare its reply.
            usleep(50_000)
            var reply = [UInt8](repeating: 0, count: DDCMessage.replyLength)
            guard read(service, DDCMessage.chipAddress, 0, &reply, UInt32(reply.count)) == kIOReturnSuccess else {
                continue
            }
            if let reading = DDCMessage.parseReply(reply, for: DDCMessage.brightness) { return reading }
        }
        return nil
    }

    func writeBrightness(_ value: UInt16) -> Bool {
        guard let write = SystemSymbols.shared.writeI2C else { return false }

        var message = DDCMessage.write(DDCMessage.brightness, value: value)
        for _ in 0..<4 {
            let result = write(
                service, DDCMessage.chipAddress, UInt32(DDCMessage.hostAddress), &message, UInt32(message.count)
            )
            // The standard asks for 50 ms before the next message.
            usleep(50_000)
            if result == kIOReturnSuccess { return true }
        }
        return false
    }

    // MARK: Discovery

    /// Finds the external monitors in the I/O Registry.
    ///
    /// Each framebuffer comes before the service that carries its control channel,
    /// so the walk remembers the last framebuffer it passed.
    static func all() -> [MonitorConnection] {
        guard let createService = SystemSymbols.shared.createService else { return [] }

        let root = IORegistryGetRootEntry(kIOMainPortDefault)
        defer { IOObjectRelease(root) }
        var iterator = io_iterator_t()
        guard IORegistryEntryCreateIterator(
            root, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator
        ) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var connections: [MonitorConnection] = []
        var framebuffer: ConnectionIdentity?

        while case let entry = IOIteratorNext(iterator), entry != IO_OBJECT_NULL {
            defer { IOObjectRelease(entry) }
            let name = name(of: entry)

            if name.contains("AppleCLCD2") || name.contains("IOMobileFramebufferShim") {
                framebuffer = identity(ofFramebuffer: entry)
            } else if name == "DCPAVServiceProxy",
                      let identity = framebuffer,
                      property("Location", of: entry) as? String == "External",
                      let service = createService(kCFAllocatorDefault, entry)?.takeRetainedValue() {
                connections.append(MonitorConnection(identity: identity, service: service))
            }
        }
        return connections
    }

    private static func identity(ofFramebuffer entry: io_registry_entry_t) -> ConnectionIdentity {
        let attributes = property("DisplayAttributes", of: entry) as? [String: Any]
        let product = attributes?["ProductAttributes"] as? [String: Any]
        let path = IORegistryEntryCopyPath(entry, kIOServicePlane)?.takeRetainedValue() as String?
        return ConnectionIdentity(
            edidUUID: property("EDID UUID", of: entry) as? String ?? "",
            serial: (product?["SerialNumber"] as? NSNumber)?.uint32Value,
            registryPath: path ?? ""
        )
    }

    private static func property(_ key: String, of entry: io_registry_entry_t) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func name(of entry: io_registry_entry_t) -> String {
        var buffer = [CChar](repeating: 0, count: MemoryLayout<io_name_t>.size)
        guard IORegistryEntryGetName(entry, &buffer) == KERN_SUCCESS else { return "" }
        return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }
}
