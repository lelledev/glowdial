import AppKit
import Carbon.HIToolbox

/// A key combination that works in every app.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    /// In Carbon's format, which is what the system's hot key function takes.
    var modifiers: UInt32
    var label: String

    static let defaultIncrease = Shortcut(
        keyCode: UInt32(kVK_UpArrow), modifiers: UInt32(controlKey | optionKey | cmdKey), label: "⌃⌥⌘↑"
    )
    static let defaultDecrease = Shortcut(
        keyCode: UInt32(kVK_DownArrow), modifiers: UInt32(controlKey | optionKey | cmdKey), label: "⌃⌥⌘↓"
    )

    /// The brightness keys on Apple keyboards. Carbon's list of key codes has no names for them.
    static let brightnessUpKey = Shortcut(keyCode: 144, modifiers: 0, label: "")
    static let brightnessDownKey = Shortcut(keyCode: 145, modifiers: 0, label: "")
}

extension Shortcut {
    /// Creates a shortcut from a key press, or returns `nil` if it would get in the way of typing.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags
        let isFunctionKey = Self.functionKeys[Int(event.keyCode)] != nil
        guard isFunctionKey || !flags.isDisjoint(with: [.control, .option, .command]) else { return nil }

        var modifiers = 0
        var label = ""
        for (flag, carbon, symbol) in [
            (NSEvent.ModifierFlags.control, controlKey, "⌃"),
            (.option, optionKey, "⌥"),
            (.shift, shiftKey, "⇧"),
            (.command, cmdKey, "⌘"),
        ] where flags.contains(flag) {
            modifiers |= carbon
            label += symbol
        }

        keyCode = UInt32(event.keyCode)
        self.modifiers = UInt32(modifiers)
        self.label = label + Self.keyName(event)
    }

    private static func keyName(_ event: NSEvent) -> String {
        if let name = functionKeys[Int(event.keyCode)] ?? namedKeys[Int(event.keyCode)] { return name }
        return event.characters(byApplyingModifiers: [])?.uppercased() ?? "?"
    }

    private static let namedKeys = [
        kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_LeftArrow: "←", kVK_RightArrow: "→",
        kVK_Space: String(localized: "Space"), kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    private static let functionKeys = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
        kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
        kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]
}
