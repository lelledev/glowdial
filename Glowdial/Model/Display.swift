import AppKit
import DisplayControl

/// A connected display and its brightness.
@Observable
final class Display: Identifiable {
    let id: CGDirectDisplayID
    /// Stays the same when the display is unplugged and connected again.
    let uuid: String
    /// The name that the person chose, or else `modelName`.
    fileprivate(set) var name: String
    /// The name that macOS shows.
    let modelName: String
    /// `nil` when it's the only display.
    let role: DisplayRole?
    let method: ControlMethod
    /// From 0 to 1, or below 0 with extra dimming.
    fileprivate(set) var brightness: Double

    init(_ display: ConnectedDisplay, method: ControlMethod, brightness: Double) {
        id = display.id
        uuid = display.uuid
        name = display.name
        modelName = display.modelName
        role = display.role
        self.method = method
        self.brightness = brightness
    }
}

/// A display as the settings list it, also when the app ignores it.
struct ConnectedDisplay: Identifiable {
    let id: CGDirectDisplayID
    let uuid: String
    /// The name that the person chose, or else `modelName`.
    fileprivate(set) var name: String
    /// The name that macOS shows.
    let modelName: String
    /// `nil` when it's the only display.
    let role: DisplayRole?

    /// Whether macOS has its own brightness control for it.
    var isMadeByApple: Bool {
        CGDisplayIsBuiltin(id) != 0 || CGDisplayVendorNumber(id) == 0x610
    }
}

/// Which displays a key press changes.
enum ShortcutTarget: String, CaseIterable {
    case displayWithPointer
    case allDisplays
}

/// The displays. Everything that changes brightness goes through here.
@Observable
final class DisplayStore {
    static let shared = DisplayStore()

    /// The displays that the app changes. It doesn't include the ignored ones.
    private(set) var displays: [Display] = []
    /// Every display that is connected.
    private(set) var connected: [ConnectedDisplay] = []
    private var ignored = Preferences.ignoredDisplays {
        didSet { Preferences.ignoredDisplays = ignored }
    }
    private(set) var isLoading = true
    /// Whether the app has changed a display's color tables since it opened.
    @ObservationIgnored private(set) var hasDimmedInSoftware = false

    @ObservationIgnored private let controller = BrightnessController(
        makeBacklight: Edition.makeBacklight, dimPicture: DimmingOverlay.isNeeded ? DimmingOverlay.dim : nil
    )
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var pending: [CGDirectDisplayID: Double] = [:]
    @ObservationIgnored private var writers: Set<CGDirectDisplayID> = []
    /// The brightness that displays got since the present search began, by display. What the search
    /// finds is older than that.
    @ObservationIgnored private var changesDuringSearch: [String: Double] = [:]
    /// The last brightness of each monitor that took commands since the app opened, by display.
    @ObservationIgnored private var answeredBefore: [String: Double] = [:]
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    /// How long to wait before each new search for a monitor that is slow to wake up.
    private static let retryDelays: [Duration] = [.seconds(3), .seconds(5), .seconds(10)]
    /// Whether the app is quitting, so that nothing changes the displays after `undoChanges`.
    @ObservationIgnored private var isUndoing = false
    /// The differences that are kept when all displays move together, until a display changes by itself.
    @ObservationIgnored private var group: BrightnessGroup?

    /// Whether all displays always have the same brightness.
    var usesOneBrightness = Preferences.usesOneBrightness {
        didSet {
            Preferences.usesOneBrightness = usesOneBrightness
            guard usesOneBrightness else { return }
            setSharedBrightness(sharedBrightness)
            DayNight.shared.update()
        }
    }

    /// Whether monitors can get darker than their own minimum. See `ExtraDimming`.
    var allowsExtraDimming = Preferences.allowsExtraDimming {
        didSet {
            Preferences.allowsExtraDimming = allowsExtraDimming
            guard !allowsExtraDimming else { return }
            group = nil
            if let brightness = Preferences.oneBrightness, brightness < 0 { Preferences.oneBrightness = 0 }
            for display in displays where display.brightness < 0 { apply(0, to: display) }
        }
    }

    /// Whether the same brightness looks the same on all displays. Each has a scale for that.
    var matchesDisplays = Preferences.matchesDisplays {
        didSet {
            Preferences.matchesDisplays = matchesDisplays
            stopPreview()
            // The percentages stay, and the light changes.
            for display in displays { send(display.brightness, to: display) }
        }
    }

    /// The scales that the person set. They're kept while matching is off.
    private var scales = Preferences.matchedLevels {
        didSet { Preferences.matchedLevels = scales }
    }

    /// The end of the scales that the displays show while the person matches them.
    @ObservationIgnored private var previewedEnd: BrightnessScale.End?
    @ObservationIgnored private var previewTask: Task<Void, Never>?

    private init() {}

    func start() {
        refresh()
        observe(NSApplication.didChangeScreenParametersNotification, in: .default)
        observe(NSWorkspace.didWakeNotification, in: NSWorkspace.shared.notificationCenter)
    }

    private func observe(_ name: Notification.Name, in center: NotificationCenter) {
        center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                // Monitors take a moment to answer after they connect or wake up.
                DisplayStore.shared.refresh(after: .seconds(2))
            }
        }
    }

    // MARK: Reading

    /// - Parameter retries: How many times to search again when a monitor that took commands before
    ///   doesn't answer.
    func refresh(after delay: Duration = .zero, retries: Int = retryDelays.count) {
        guard !isUndoing else { return }
        refreshTask?.cancel()
        retryTask?.cancel()
        refreshTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }

            // Otherwise the displays would report the level that they only show for a moment.
            stopPreview()
            while !writers.isEmpty, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(20)) }
            guard !Task.isCancelled else { return }

            let screens = Self.connectedDisplays()
            connected = screens
            let used = screens.filter { !ignored.contains($0.uuid) }
            let unused = screens.filter { ignored.contains($0.uuid) }
            changesDuringSearch = [:]
            let statuses = await controller.inspect(
                used.map(\.id), ignoring: unused.map(\.id),
                scales: Dictionary(used.map { ($0.id, scale(of: $0.uuid)) }) { first, _ in first }
            )
            guard !Task.isCancelled else { return }

            var isWaiting = false
            displays = zip(used, statuses).map { screen, status in
                // Software dimming would come on top of the backlight, so first give the monitor more time.
                if status.method == .software, retries > 0, let brightness = answeredBefore[screen.uuid] {
                    isWaiting = true
                    return Display(screen, method: .monitor, brightness: brightness)
                }
                return Display(
                    screen,
                    method: status.method,
                    brightness: brightness(of: screen, status: status)
                )
            }
            for display in displays {
                answeredBefore[display.uuid] = display.method == .monitor ? display.brightness : nil
            }
            if isWaiting {
                retryTask = Task {
                    try? await Task.sleep(for: Self.retryDelays[Self.retryDelays.count - retries])
                    guard !Task.isCancelled else { return }
                    refresh(retries: retries - 1)
                }
            }
            group = nil
            isLoading = false
            ShortcutCenter.shared.register()

            DayNight.shared.update()
            if usesOneBrightness { matchBrightness() }

            // macOS resets software dimming when the displays change. A display that changed during the
            // search may also need another kind of command now.
            for display in displays
            where display.method == .software || isDimmedInSoftware(display)
                || changesDuringSearch[display.uuid] != nil {
                send(display.brightness, to: display)
            }
        }
    }

    /// The brightness that a display reports, or the saved one for what it can't report.
    private func brightness(of display: ConnectedDisplay, status: DisplayStatus) -> Double {
        guard let brightness = status.brightness else { return Preferences.softwareBrightness(for: display.uuid) }
        if let newer = changesDuringSearch[display.uuid] { return newer }
        guard allowsExtraDimming, status.method == .monitor, brightness == 0 else { return brightness }
        return Preferences.extraDimming[display.uuid] ?? 0
    }

    /// Whether the app makes the picture of a display darker now.
    private func isDimmedInSoftware(_ display: Display) -> Bool {
        isDimmedInSoftware(display, at: display.brightness)
    }

    private func isDimmedInSoftware(_ display: Display, at brightness: Double) -> Bool {
        switch display.method {
        case .system: false
        case .monitor: brightness < 0
        case .software: scale(of: display.uuid).level(at: brightness) < 1
        }
    }

    func isIgnored(_ display: ConnectedDisplay) -> Bool {
        ignored.contains(display.uuid)
    }

    /// Leaves a display alone from now on, or starts to change it again.
    func setIgnored(_ isIgnored: Bool, _ display: ConnectedDisplay) {
        // Otherwise the display would keep the level that it only shows for a moment.
        stopPreview()
        // From here on, its level is the person's own choice, and not something to undo.
        Preferences.originalLevels[display.uuid] = nil
        if isIgnored {
            ignored.insert(display.uuid)
            // Software dimming would stay on a display that the app no longer changes.
            if let dimmed = displays.first(where: { $0.uuid == display.uuid }), isDimmedInSoftware(dimmed) {
                apply(dimmed.method == .software ? 1 : 0, to: dimmed)
            }
            group = nil
            displays.removeAll { $0.uuid == display.uuid }
        } else {
            ignored.remove(display.uuid)
        }
        // This also stops a search that began before the change.
        refresh()
    }

    /// Gives a display that was just connected the brightness of the others.
    private func matchBrightness() {
        let brightness = Preferences.oneBrightness ?? sharedBrightness
        // Monitors round the value, so a small difference is none.
        for display in displays {
            let brightness = max(brightness, range(of: display).lowerBound)
            if abs(display.brightness - brightness) > 0.02 { apply(brightness, to: display) }
        }
    }

    /// Searches for displays again and returns when the search is done.
    func detect() async {
        // The person waits for this, and may have just turned off DDC/CI, so what it finds counts at once.
        refresh(retries: 0)
        // Another search may replace this one, and then that one has the result.
        while let task = refreshTask {
            await task.value
            if task == refreshTask { return }
        }
    }

    /// Returns when the first search for displays is done.
    func waitUntilLoaded() async {
        if refreshTask == nil { refresh() }
        // A cancelled search ends early, and by then `refreshTask` is the one that replaced it.
        while isLoading, !isUndoing, let refreshTask { await refreshTask.value }
    }

    /// Picks up changes that macOS made, such as automatic brightness.
    func refreshSystemBrightness(of changed: [Display]? = nil) async {
        for display in changed ?? displays where display.method == .system {
            if let brightness = await controller.systemBrightness(of: display.id, scale: scale(of: display.uuid)),
               previewedEnd == nil, !writers.contains(display.id), brightness != display.brightness {
                group = nil
                display.brightness = brightness
            }
        }
    }

    /// Whether macOS keeps the keyboard's brightness keys for its own displays.
    var leavesBrightnessKeysToMacOS: Bool {
        // Glowdial Lite can't change the backlight, so it must not take the keys away from it.
        Edition.isLite ? connected.contains(where: \.isMadeByApple) : displays.allSatisfy { $0.method == .system }
    }

    // MARK: Changing

    /// The brightness that a display can have. Below 0 is extra dimming, only for monitors whose
    /// backlight the app controls.
    func range(of display: Display) -> ClosedRange<Double> {
        (allowsExtraDimming && display.method == .monitor ? ExtraDimming.minimum : 0)...1
    }

    /// The range of the shared slider. Displays that keep their differences go below 0 only if
    /// they all can. With one brightness, the ones that can't wait at 0.
    var sharedRange: ClosedRange<Double> {
        let minimums = displays.map { range(of: $0).lowerBound }
        return ((usesOneBrightness ? minimums.min() : minimums.max()) ?? 0)...1
    }

    /// Changes one display, or all of them if they share one brightness.
    func setBrightness(_ brightness: Double, of display: Display) {
        if usesOneBrightness { return setSharedBrightness(brightness) }
        group = nil
        apply(brightness, to: display)
    }

    /// The brightness of the brightest display, which the shared slider shows.
    var sharedBrightness: Double {
        let brightest = displays.map(\.brightness).max() ?? 0
        // Below 0, a display without extra dimming stays at 0 and doesn't count.
        guard usesOneBrightness, brightest <= 0 else { return brightest }
        return displays.map(\.brightness).min() ?? 0
    }

    /// Changes all displays together. They keep the difference between them, unless they share one brightness.
    func setSharedBrightness(_ brightness: Double) {
        // With no displays the brightness reads as 0, which must not be saved for later.
        guard !displays.isEmpty else { return }
        if usesOneBrightness {
            group = nil
            Preferences.oneBrightness = min(max(brightness, sharedRange.lowerBound), 1)
            for display in displays { apply(brightness, to: display) }
            return
        }
        let group = group ?? BrightnessGroup(levels: displays.map(\.brightness))
        self.group = group
        for (display, level) in zip(displays, group.levels(at: brightness)) {
            apply(level, to: display)
        }
    }

    private func apply(_ brightness: Double, to display: Display) {
        let brightness = min(max(brightness, range(of: display).lowerBound), 1)
        display.brightness = brightness
        changesDuringSearch[display.uuid] = brightness
        switch display.method {
        case .system:
            break
        case .monitor:
            answeredBefore[display.uuid] = brightness
            let extraDimming = brightness < 0 ? brightness : nil
            if Preferences.extraDimming[display.uuid] != extraDimming {
                Preferences.extraDimming[display.uuid] = extraDimming
            }
        case .software:
            Preferences.setSoftwareBrightness(brightness, for: display.uuid)
        }
        send(brightness, to: display)
    }

    /// Sends a brightness to a display, without a change to the one that the app shows and saves.
    private func send(_ brightness: Double, to display: Display) {
        guard !isUndoing else { return }
        if isDimmedInSoftware(display, at: brightness) { hasDimmedInSoftware = true }
        pending[display.id] = brightness
        // A slider moves faster than a monitor can follow, so each display has one
        // writer that sends only the latest value.
        guard writers.insert(display.id).inserted else { return }
        Task {
            // An ignored display may still get one last change, which is nothing to undo later.
            if Preferences.originalLevels[display.uuid] == nil, let level = await controller.ownLevel(of: display.id),
               !ignored.contains(display.uuid) {
                Preferences.originalLevels[display.uuid] = level
            }
            while let next = pending.removeValue(forKey: display.id) {
                // A search may have found another way to control the display since this began.
                let method = displays.first { $0.id == display.id }?.method ?? display.method
                // An ignored display gets its whole picture back, not the matched one.
                let isLeftAlone = method == .software && ignored.contains(display.uuid)
                let scale = isLeftAlone ? .full : self.scale(of: display.uuid)
                if await controller.setBrightness(next, of: display.id, using: method, scale: scale) {
                    DayNight.shared.didSetBrightness(of: display)
                }
            }
            writers.remove(display.id)
        }
    }

    /// Gives the displays the levels back that they had before the app changed them. Only for when
    /// the app quits, because it changes nothing after this.
    func undoChanges() async {
        isUndoing = true
        refreshTask?.cancel()
        retryTask?.cancel()
        previewTask?.cancel()
        pending = [:]
        while !writers.isEmpty, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(20)) }

        // Software dimming ends when the app does. A monitor that stopped answering is also dimmed in
        // software, and its level isn't one for that.
        for display in displays where display.method != .software {
            guard let level = Preferences.originalLevels[display.uuid] else { continue }
            // A display that doesn't answer keeps its entry, so that the next time can still undo it.
            if await controller.setBrightness(level, of: display.id, using: display.method) {
                Preferences.originalLevels[display.uuid] = nil
            }
        }
    }

    /// Moves the brightness one step and shows the result on screen.
    ///
    /// - Parameter isRepeat: Whether the key is still down since the last step.
    func step(up: Bool, target: ShortcutTarget, isRepeat: Bool = false) async {
        if !isRepeat {
            // macOS may have changed its own displays since the last step, for example with automatic brightness.
            let isShared = usesOneBrightness || target == .allDisplays
            await refreshSystemBrightness(of: isShared ? displays : displayWithPointer.map { [$0] } ?? [])
        }
        guard !isUndoing else { return }
        if usesOneBrightness || target == .allDisplays {
            setSharedBrightness(BrightnessStep.next(from: sharedBrightness, up: up, minimum: sharedRange.lowerBound))
            for display in displays { BrightnessHUD.shared.show(display) }
        } else if let display = displayWithPointer {
            let minimum = range(of: display).lowerBound
            setBrightness(BrightnessStep.next(from: display.brightness, up: up, minimum: minimum), of: display)
            BrightnessHUD.shared.show(display)
        }
    }

    var displayWithPointer: Display? {
        let location = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(location, $0.frame, false) }
        // On an ignored display, the keys do nothing. They don't change another display instead.
        if let id = screen?.displayID, connected.contains(where: { $0.id == id }) {
            return displays.first { $0.id == id }
        }
        return displays.first
    }

    // MARK: Matching

    /// The part of its own range that a display uses.
    private func scale(of uuid: String) -> BrightnessScale {
        matchesDisplays ? scales[uuid, default: .full] : .full
    }

    /// The display's own level at one end of its scale.
    func matchedLevel(of display: Display, at end: BrightnessScale.End) -> Double {
        let scale = scales[display.uuid, default: .full]
        return end == .low ? scale.low : scale.high
    }

    /// Moves one end of a display's scale. All displays show that end for a moment, to compare them.
    func setMatchedLevel(_ level: Double, of display: Display, at end: BrightnessScale.End) {
        let scale = scales[display.uuid, default: .full].setting(end, to: level)
        scales[display.uuid] = scale == .full ? nil : scale

        if previewedEnd == end {
            send(end.brightness, to: display)
        } else {
            previewedEnd = end
            for display in displays { send(end.brightness, to: display) }
        }
        previewTask?.cancel()
        previewTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            stopPreview()
        }
    }

    /// Gives the displays their own brightness back after a comparison.
    func stopPreview() {
        previewTask?.cancel()
        guard previewedEnd != nil else { return }
        previewedEnd = nil
        for display in displays { send(display.brightness, to: display) }
    }

    // MARK: Names

    /// Gives a display another name in this app. An empty one brings back the name that macOS shows.
    func rename(_ display: ConnectedDisplay, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let isCustom = !name.isEmpty && name != display.modelName
        Preferences.displayNames[display.uuid] = isCustom ? name : nil

        let newName = isCustom ? name : display.modelName
        for index in connected.indices where connected[index].uuid == display.uuid { connected[index].name = newName }
        for item in displays where item.uuid == display.uuid { item.name = newName }
    }

    // MARK: Connected displays

    /// The screens in the order of macOS, then the displays that mirror one of them.
    private static func connectedDisplays() -> [ConnectedDisplay] {
        let screens = NSScreen.screens.compactMap { screen in screen.displayID.map { ($0, screen.localizedName) } }
        let mirrors = MirroringDisplay.all { Edition.displayNames(of: $0) }
            .filter { mirror in !screens.contains { $0.0 == mirror.id } }
            .map { ($0.id, $0.name ?? String(localized: "Display")) }
        let all = screens + mirrors
        let names = Preferences.displayNames
        return all.map { id, modelName in
            let uuid = Self.uuid(of: id)
            return ConnectedDisplay(
                id: id, uuid: uuid, name: names[uuid] ?? modelName, modelName: modelName,
                role: all.count > 1 ? DisplayRole(of: id) : nil
            )
        }
    }

    private static func uuid(of id: CGDirectDisplayID) -> String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return String(id) }
        return CFUUIDCreateString(nil, uuid) as String
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
