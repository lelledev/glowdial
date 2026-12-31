import AppKit
import DisplayControl

/// Connects the keyboard to the displays.
@Observable
final class ShortcutCenter {
    static let shared = ShortcutCenter()

    enum Action: CaseIterable {
        case increase, decrease

        fileprivate var key: String {
            self == .increase ? Preferences.Key.increaseShortcut : Preferences.Key.decreaseShortcut
        }

        fileprivate var defaultShortcut: Shortcut {
            self == .increase ? .defaultIncrease : .defaultDecrease
        }
    }

    private(set) var shortcuts: [Action: Shortcut] = [:]
    /// Shortcuts that macOS refused, usually because another app has them.
    private(set) var unavailable: Set<Action> = []

    /// Shortcuts stop working while the person records a new one.
    var isRecording = false {
        didSet { register() }
    }

    /// Whether the keyboard's brightness keys change the displays. On unless the person turns it off.
    var usesBrightnessKeys = Preferences.usesBrightnessKeys {
        didSet {
            Preferences.usesBrightnessKeys = usesBrightnessKeys
            register()
        }
    }

    /// Whether the shortcuts that the person chose work. They're kept while this is off.
    var usesCustomShortcuts = Preferences.usesCustomShortcuts {
        didSet {
            Preferences.usesCustomShortcuts = usesCustomShortcuts
            register()
        }
    }

    @ObservationIgnored private var hotKeys: [HotKey] = []
    @ObservationIgnored private var repeatTask: Task<Void, Never>?

    private init() {}

    func start() {
        for action in Action.allCases {
            let data = UserDefaults.standard.data(forKey: action.key)
            // Empty data means that the person removed the shortcut.
            shortcuts[action] = data.map { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? action.defaultShortcut
        }
        register()
    }

    func setShortcut(_ shortcut: Shortcut?, for action: Action) {
        shortcuts[action] = shortcut
        let data = shortcut.flatMap { try? JSONEncoder().encode($0) } ?? Data()
        UserDefaults.standard.set(data, forKey: action.key)
        register()
    }

    /// Registers the keys again. The displays decide whether that includes the brightness keys.
    func register() {
        repeatTask?.cancel()
        hotKeys.forEach { $0.unregister() }
        hotKeys = []
        unavailable = []
        guard !isRecording else { return }

        if usesCustomShortcuts {
            for (action, shortcut) in shortcuts
            where !register(shortcut, for: action, target: { Preferences.shortcutTarget }) {
                unavailable.insert(action)
            }
        }

        // macOS already handles these keys for its own displays, so take them only for others.
        if usesBrightnessKeys, !DisplayStore.shared.leavesBrightnessKeysToMacOS {
            _ = register(.brightnessUpKey, for: .increase, target: { Preferences.brightnessKeyTarget })
            _ = register(.brightnessDownKey, for: .decrease, target: { Preferences.brightnessKeyTarget })
        }
    }

    /// - Parameter target: Read at each key press, because the person can change it at any time.
    private func register(
        _ shortcut: Shortcut, for action: Action, target: @escaping () -> ShortcutTarget
    ) -> Bool {
        let hotKey = HotKey(shortcut) { [weak self] isPressed in
            self?.handle(action, target: target, isPressed: isPressed)
        }
        guard let hotKey else { return false }
        hotKeys.append(hotKey)
        return true
    }

    /// Hot keys don't repeat by themselves, so this repeats at the speed set in System Settings.
    private func handle(_ action: Action, target: @escaping () -> ShortcutTarget, isPressed: Bool) {
        repeatTask?.cancel()
        guard isPressed else { return }
        repeatTask = Task {
            await DisplayStore.shared.step(up: action == .increase, target: target())
            try? await Task.sleep(for: .seconds(NSEvent.keyRepeatDelay))
            while !Task.isCancelled {
                await DisplayStore.shared.step(up: action == .increase, target: target(), isRepeat: true)
                try? await Task.sleep(for: .seconds(max(NSEvent.keyRepeatInterval, 0.05)))
            }
        }
    }
}
