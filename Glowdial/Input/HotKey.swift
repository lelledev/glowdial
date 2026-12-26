import Carbon.HIToolbox

/// A system-wide keyboard shortcut.
///
/// This uses Carbon's hot key function because it is the only one that needs no
/// permission: macOS tells the app about this one combination and nothing else.
/// Event taps and global monitors see other key presses too, so macOS asks first.
final class HotKey {
    private static var actions: [UInt32: (_ isPressed: Bool) -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static let signature: OSType = 0x474C_4F57 // "GLOW"

    private let id: UInt32
    private var reference: EventHotKeyRef?

    /// Returns `nil` if macOS refuses the combination, for example because it is taken.
    init?(_ shortcut: Shortcut, action: @escaping (_ isPressed: Bool) -> Void) {
        Self.installHandler
        id = Self.nextID
        Self.nextID += 1
        let status = RegisterEventHotKey(
            shortcut.keyCode, shortcut.modifiers,
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(), 0, &reference
        )
        guard status == noErr else { return nil }
        Self.actions[id] = action
    }

    func unregister() {
        Self.actions[id] = nil
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }

    private static let installHandler: Void = {
        let events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKey = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            let id = hotKey.id
            let isPressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated { HotKey.actions[id]?(isPressed) }
            return noErr
        }, events.count, events, nil, nil)
    }()
}
