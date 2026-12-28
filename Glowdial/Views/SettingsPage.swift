import DisplayControl
import ServiceManagement
import SwiftUI

/// The settings, as a page of the menu.
struct SettingsPage: View {
    let goBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            MenuSeparator()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DisplaySettings()
                    MenuSeparator()
                    DayNightSettings()
                    MenuSeparator()
                    BrightnessKeySettings()
                    MenuSeparator()
                    ShortcutSettings()
                    MenuSeparator()
                    GeneralSettings()
                    SettingsFooter()
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            // The page is as tall as the settings. On a small screen it stops there, and they scroll.
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var header: some View {
        Button(action: goBack) {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: "chevron.left")
                Text("Settings")
                    .fontWeight(.semibold)
            }
        }
        .buttonStyle(MenuRowButtonStyle(height: MenuMetrics.rowHeight))
        .keyboardShortcut("[")
        .help("Back")
        .accessibilityLabel("Back")
    }

    /// The menu can open on any screen, so it has to fit on the smallest one, with room for the header.
    private var maxHeight: CGFloat {
        (NSScreen.screens.map(\.visibleFrame.height).min() ?? 800) - 96
    }
}

/// A title with the settings that belong to it.
private struct SettingsSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuHeading(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Rows that come and go stop at the separators, so they never show through the next section.
        .clipped()
    }
}

/// Small text that explains a setting.
struct SettingsNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    /// Lines something up with the text of the rows that have an icon.
    func besideIcons() -> some View {
        padding(.leading, MenuMetrics.textInset)
            .padding(.trailing, MenuMetrics.inset)
            .padding(.vertical, 4)
    }
}

/// A small slider with a short name on the left, under the icons, and its level on the right.
private struct SettingsSlider: View {
    let name: Text
    let title: Text
    var range: ClosedRange<Double> = 0...1
    @Binding var level: Double

    var body: some View {
        HStack(spacing: MenuMetrics.iconSpacing) {
            name
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
                .frame(width: MenuMetrics.iconSize)
                .accessibilityHidden(true)
            BrightnessSlider(title: title, range: range, brightness: $level)
                .controlSize(.small)
            BrightnessText(brightness: level, showsOnlySymbol: true)
                .lineLimit(1)
                .frame(width: 38, alignment: .trailing)
        }
        .frame(height: 24)
        .padding(.horizontal, MenuMetrics.inset)
    }
}

private struct DisplaySettings: View {
    @Environment(DisplayStore.self) private var store

    var body: some View {
        @Bindable var store = store

        SettingsSection("Displays") {
            ForEach(store.connected) { display in
                DisplaySettingsRow(display: display)
            }
            DetectDisplaysButton()
            if store.displays.count > 1 {
                MenuToggle(symbol: "display.2", isOn: $store.usesOneBrightness) {
                    Text("Use one brightness for all displays")
                }
            }
            if store.connected.count > 1 { MatchingSettings() }
            if store.displays.contains(where: { $0.method == .monitor }) {
                MenuToggle(symbol: "moon.fill", isOn: $store.allowsExtraDimming) {
                    Text("Allow extra dimming")
                }
                SettingsNote("Goes on below a monitor’s lowest brightness. It darkens the picture, not the backlight, so colors lose contrast.")
                    .besideIcons()
            }
            if Edition.isLite {
                SettingsNote("Glowdial Lite makes the picture darker. The backlight stays the same.")
                    .besideIcons()
            } else if store.displays.contains(where: { $0.method == .software }) {
                SettingsNote("If a monitor shows “Dimmed in software”, turn on DDC/CI in the monitor’s own menu, or connect it without a hub. Then click Detect Displays.")
                    .besideIcons()
            }
        }
    }
}

/// Sets which level of each display stands for 0% and for 100%, so that they look equally bright.
private struct MatchingSettings: View {
    @Environment(DisplayStore.self) private var store

    var body: some View {
        @Bindable var store = store

        MenuToggle(symbol: "equal", isOn: $store.matchesDisplays) {
            Text("Match how bright displays look")
        }
        if store.matchesDisplays, !store.displays.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(store.displays) { display in
                    SliderGroupName(display.name)
                    slider(for: display, at: .low, title: "At 0%")
                    slider(for: display, at: .high, title: "At 100%")
                }
            }
            .onDisappear { store.stopPreview() }
            SettingsNote("All displays show 0% or 100% while you move a slider. Move it until they look equally bright.")
                .besideIcons()
        }
    }

    private func slider(for display: Display, at end: BrightnessScale.End, title: LocalizedStringResource) -> some View {
        SettingsSlider(
            name: Text(end.brightness, format: .percent),
            title: Text(verbatim: "\(display.name), \(String(localized: title))"),
            level: Binding {
                store.matchedLevel(of: display, at: end)
            } set: {
                store.setMatchedLevel($0, of: display, at: end)
            }
        )
    }
}

/// The name of the display that the sliders under it belong to.
private struct SliderGroupName: View {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    var body: some View {
        Text(name)
            .lineLimit(1)
            .frame(height: 24)
            .padding(.leading, MenuMetrics.textInset)
            .padding(.trailing, MenuMetrics.inset)
    }
}

/// Searches for displays, and says what it found.
private struct DetectDisplaysButton: View {
    @Environment(DisplayStore.self) private var store

    @State private var isSearching = false
    @State private var result: String?

    var body: some View {
        Button {
            Task { await search() }
        } label: {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: "arrow.clockwise")
                Text("Detect Displays")
                Spacer()
                if isSearching {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Looking for displays…")
                } else if let result {
                    Text(result)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(MenuRowButtonStyle(height: MenuMetrics.rowHeight))
        .disabled(isSearching)
        .animation(.default, value: isSearching)
        .animation(.default, value: result)
        // The result goes away after a while. A new search cancels this.
        .task(id: result) {
            guard result != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            result = nil
        }
    }

    private func search() async {
        isSearching = true
        result = nil
        // Most searches are too quick to see, so the spinner stays for at least a moment.
        async let moment: Void? = try? Task.sleep(for: .seconds(0.7))
        await store.detect()
        _ = await moment
        isSearching = false

        let found = String(localized: "\(store.connected.count) displays found")
        result = found
        AccessibilityNotification.Announcement(found).post()
    }
}

private struct DayNightSettings: View {
    @Environment(DisplayStore.self) private var store
    @Environment(DayNight.self) private var dayNight

    var body: some View {
        @Bindable var dayNight = dayNight

        SettingsSection("Day and Night") {
            MenuToggle(symbol: "circle.lefthalf.filled", isOn: $dayNight.isEnabled) {
                Text("Follow light and dark mode")
            }
            if dayNight.isEnabled, !store.displays.isEmpty {
                if store.usesOneBrightness, let display = store.displays.first {
                    levels(of: display, name: String(localized: "All displays"))
                } else {
                    ForEach(store.displays) { display in
                        levels(of: display, name: display.name)
                    }
                }
                SettingsNote("To switch by time of day, set Appearance to Auto in System Settings.")
                    .besideIcons()
            }
        }
    }

    @ViewBuilder private func levels(of display: Display, name: String) -> some View {
        SliderGroupName(name)
        slider(for: display, name: name, in: .light)
        slider(for: display, name: name, in: .dark)
    }

    private func slider(for display: Display, name: String, in appearance: Appearance) -> some View {
        SettingsSlider(
            name: Text(appearance.title),
            title: Text(verbatim: "\(name), \(String(localized: appearance.title))"),
            range: dayNight.range(for: display),
            level: Binding {
                dayNight.level(for: display, in: appearance)
            } set: {
                dayNight.setLevel($0, for: display, in: appearance)
            }
        )
    }
}

private struct BrightnessKeySettings: View {
    @Environment(DisplayStore.self) private var store
    @Environment(ShortcutCenter.self) private var center
    @AppStorage(Preferences.Key.brightnessKeyTarget) private var target = ShortcutTarget.displayWithPointer

    var body: some View {
        @Bindable var center = center

        SettingsSection("Brightness Keys") {
            MenuToggle(symbol: "sun.max.fill", isOn: $center.usesBrightnessKeys) {
                // The symbols on the keys themselves. Not every keyboard has them on F1 and F2.
                Text("Use \(Image(systemName: "sun.min")) and \(Image(systemName: "sun.max"))")
                    .accessibilityLabel("Use the keyboard’s brightness keys")
            }
            if center.usesBrightnessKeys {
                if !store.displays.isEmpty, store.leavesBrightnessKeysToMacOS {
                    Group {
                        if Edition.isLite {
                            SettingsNote("While a built-in or Apple display is connected, macOS handles the keys. Custom shortcuts still work.")
                        } else {
                            SettingsNote("If only displays that macOS controls are connected, macOS handles the keys.")
                        }
                    }
                    .besideIcons()
                } else if !store.usesOneBrightness {
                    TargetPicker(title: "Keys change", target: $target)
                }
            }
        }
    }
}

private struct ShortcutSettings: View {
    @Environment(DisplayStore.self) private var store
    @Environment(ShortcutCenter.self) private var center
    @AppStorage(Preferences.Key.shortcutTarget) private var target = ShortcutTarget.displayWithPointer

    var body: some View {
        @Bindable var center = center

        SettingsSection("Custom Shortcuts") {
            MenuToggle(symbol: "command", isOn: $center.usesCustomShortcuts) {
                Text("Use custom shortcuts")
            }
            if center.usesCustomShortcuts {
                ShortcutRow(title: "Decrease", label: "Decrease brightness", action: .decrease)
                ShortcutRow(title: "Increase", label: "Increase brightness", action: .increase)
                if !store.usesOneBrightness {
                    TargetPicker(title: "Shortcuts change", target: $target)
                }
            }
        }
    }
}

private struct ShortcutRow: View {
    @Environment(ShortcutCenter.self) private var center
    let title: LocalizedStringKey
    /// The whole name, for VoiceOver.
    let label: LocalizedStringKey
    let action: ShortcutCenter.Action

    var body: some View {
        HStack {
            Text(title)
                .accessibilityHidden(true)
            Spacer()
            ShortcutRecorder(action: action)
                .controlSize(.small)
        }
        .frame(height: 28)
        .padding(.leading, MenuMetrics.textInset)
        .padding(.trailing, MenuMetrics.inset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
        if center.unavailable.contains(action) {
            SettingsNote("Another app uses this shortcut. Choose a different one.")
                .besideIcons()
        }
    }
}

/// Which displays the keys change, as a list with a checkmark.
private struct TargetPicker: View {
    let title: LocalizedStringKey
    @Binding var target: ShortcutTarget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsNote(title)
                .besideIcons()
                .accessibilityHidden(true)
            MenuChoice(title: "Display with the pointer", isSelected: target == .displayWithPointer) {
                target = .displayWithPointer
            }
            MenuChoice(title: "All displays", isSelected: target == .allDisplays) {
                target = .allDisplays
            }
        }
        // Room for the highlight of the last row, which is a bit taller than the row.
        .padding(.bottom, 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }
}

private struct GeneralSettings: View {
    @State private var loginStatus = LoginItem.status
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuToggle(symbol: "person.fill", isOn: opensAtLogin) {
                Text("Open at login")
            }
            if loginStatus == .requiresApproval {
                VStack(alignment: .leading, spacing: 6) {
                    SettingsNote("Turned off in System Settings")
                    Button("Open System Settings…") { SMAppService.openSystemSettingsLoginItems() }
                        .controlSize(.small)
                }
                .besideIcons()
            } else if let loginError {
                Text(loginError)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .besideIcons()
            }
            if let updater = Edition.updater { UpdateSettings(updater: updater) }
        }
        // The person may have changed it in System Settings since the last time.
        .onAppear { loginStatus = LoginItem.status }
    }

    private var opensAtLogin: Binding<Bool> {
        Binding {
            loginStatus == .enabled
        } set: {
            do {
                try LoginItem.setEnabled($0)
                loginError = nil
            } catch {
                loginError = error.localizedDescription
            }
            loginStatus = LoginItem.status
        }
    }
}

private struct UpdateSettings: View {
    let updater: any Updater

    var body: some View {
        MenuToggle(symbol: "calendar", isOn: checksAutomatically) {
            Text("Check for updates every day")
        }
        Button {
            updater.check()
        } label: {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: "arrow.down")
                Text("Check for Updates…")
            }
        }
        .buttonStyle(MenuRowButtonStyle(height: MenuMetrics.rowHeight))
    }

    private var checksAutomatically: Binding<Bool> {
        Binding {
            updater.checksAutomatically
        } set: {
            updater.checksAutomatically = $0
        }
    }
}

/// Which version this is, with links that open in the browser.
private struct SettingsFooter: View {
    private static let website = URL(string: "https://lelle.dev/glowdial")!
    // Apps in the Mac App Store need this link.
    private static let privacyPolicy = URL(string: "https://lelle.dev/glowdial/privacy")!

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if Edition.updater == nil {
                SettingsNote("\(Edition.name) \(Bundle.main.version). Never goes online, collects no data.")
            } else {
                SettingsNote("\(Edition.name) \(Bundle.main.version). Goes online only for updates, collects no data.")
            }
            HStack(spacing: 12) {
                Link(destination: Self.website) { Text(verbatim: "lelle.dev/glowdial") }
                Link("Privacy Policy", destination: Self.privacyPolicy)
            }
            .font(.caption)
        }
        .padding(.horizontal, MenuMetrics.inset)
        .padding(.top, 6)
        // The same space as at the sides.
        .padding(.bottom, MenuMetrics.inset)
    }
}

private extension Appearance {
    var title: LocalizedStringResource {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

private extension Bundle {
    var version: String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
