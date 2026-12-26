import DisplayControl
import ServiceManagement
import SwiftUI

enum SettingsMetrics {
    /// Apple's guidelines ask for about 12 points around controls with a border.
    static let spacing: CGFloat = 12
    /// Every row is at least as tall as a small control, so that they're evenly spaced.
    static let rowHeight: CGFloat = 20
}

/// The settings, as a page of the menu.
struct SettingsPage: View {
    let goBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            MenuSeparator(spacing: SettingsMetrics.spacing)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DisplaySettings()
                    MenuSeparator(spacing: SettingsMetrics.spacing)
                    DayNightSettings()
                    MenuSeparator(spacing: SettingsMetrics.spacing)
                    BrightnessKeySettings()
                    MenuSeparator(spacing: SettingsMetrics.spacing)
                    ShortcutSettings()
                    MenuSeparator(spacing: SettingsMetrics.spacing)
                    GeneralSettings()
                    MenuSeparator(spacing: SettingsMetrics.spacing)
                    SupportSettings()
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            // The page is as tall as the settings. On a small screen it stops there, and they scroll.
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
        }
        // With the menu's own padding, the margin is the same on all sides.
        .padding(.vertical, MenuMetrics.inset)
    }

    private var header: some View {
        Text("Settings")
            .fontWeight(.semibold)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, minHeight: 28)
            .overlay(alignment: .leading) {
                Button(action: goBack) {
                    Label("Back", systemImage: "chevron.left")
                        .labelStyle(.iconOnly)
                        // The button adds 6 points on each side, which makes a circle of 28 points.
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .keyboardShortcut("[")
                .help("Back")
                .padding(.leading, MenuMetrics.inset)
            }
    }

    /// The menu can open on any screen, so it has to fit on the smallest one, with room for the header.
    private var maxHeight: CGFloat {
        (NSScreen.screens.map(\.visibleFrame.height).min() ?? 800) - 96
    }
}

/// A title with the settings that belong to it.
private struct SettingsSection<Accessory: View, Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var accessory: Accessory
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsMetrics.spacing) {
            HStack {
                Text(title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                accessory.controlSize(.small)
            }
            content
        }
        .padding(.horizontal, MenuMetrics.inset)
        // Rows that come and go stop at the separators, so they never show through the next section.
        .clipShape(Rectangle().inset(by: -SettingsMetrics.spacing))
    }
}

private extension SettingsSection where Accessory == EmptyView {
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title: title, accessory: { EmptyView() }, content: content)
    }
}

/// A name on the left, and a control on the right.
private struct SettingsRow<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            content.controlSize(.small)
        }
        .frame(minHeight: SettingsMetrics.rowHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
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
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A name on the left, with a note under it if there is one, and a switch at the right edge.
private struct SettingsToggle<Label: View>: View {
    var note: LocalizedStringKey?
    @Binding var isOn: Bool
    @ViewBuilder let label: Label

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 1) {
                label.lineLimit(1)
                if let note { SettingsNote(note) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        // A mini switch is as tall as the other controls, so the rows have the same height.
        .controlSize(.mini)
        .frame(minHeight: SettingsMetrics.rowHeight)
    }
}

private extension SettingsToggle where Label == Text {
    init(title: Text, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { title }
    }
}

private struct DisplaySettings: View {
    @Environment(DisplayStore.self) private var store

    var body: some View {
        @Bindable var store = store

        SettingsSection(title: "Displays") {
            DetectDisplaysButton()
        } content: {
            ForEach(store.connected) { display in
                DisplaySettingsRow(display: display)
            }
            if store.displays.count > 1 {
                SettingsToggle(title: Text("Use one brightness for all displays"), isOn: $store.usesOneBrightness)
            }
            if store.connected.count > 1 { MatchingSettings() }
            if store.displays.contains(where: { $0.method == .monitor }) {
                SettingsToggle(
                    note: "Goes on below a monitor’s lowest brightness. It darkens the picture, not the backlight, so colors lose contrast.",
                    isOn: $store.allowsExtraDimming
                ) {
                    Text("Allow extra dimming")
                }
            }
            if Edition.isLite {
                SettingsNote("Glowdial Lite makes the picture darker. The backlight stays the same.")
            } else if store.displays.contains(where: { $0.method == .software }) {
                SettingsNote("If a monitor shows “Dimmed in software”, turn on DDC/CI in the monitor’s own menu, or connect it without a hub. Then click Detect Displays.")
            }
        }
    }

}

/// Sets which level of each display stands for 0% and for 100%, so that they look equally bright.
private struct MatchingSettings: View {
    @Environment(DisplayStore.self) private var store

    var body: some View {
        @Bindable var store = store

        SettingsToggle(title: Text("Match how bright displays look"), isOn: $store.matchesDisplays)
        if store.matchesDisplays, !store.displays.isEmpty {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text(verbatim: "")
                    Text("At 0%")
                    Text("At 100%")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
                ForEach(store.displays) { display in
                    GridRow {
                        // A long name would leave no room for the sliders.
                        Text(display.name)
                            .lineLimit(1)
                            .frame(width: 72, alignment: .leading)
                            .help(Text(verbatim: display.name))
                        slider(for: display, at: .low, title: "At 0%")
                        slider(for: display, at: .high, title: "At 100%")
                    }
                }
            }
            .onDisappear { store.stopPreview() }
            SettingsNote("All displays show 0% or 100% while you move a slider. Move it until they look equally bright.")
        }
    }

    private func slider(for display: Display, at end: BrightnessScale.End, title: LocalizedStringResource) -> some View {
        let level = Binding {
            store.matchedLevel(of: display, at: end)
        } set: {
            store.setMatchedLevel($0, of: display, at: end)
        }
        return HStack(spacing: 4) {
            BrightnessSlider(
                title: Text(verbatim: "\(display.name), \(String(localized: title))"), range: 0...1, brightness: level
            )
            .controlSize(.small)
            BrightnessText(brightness: level.wrappedValue)
                .lineLimit(1)
                .frame(width: 38, alignment: .trailing)
        }
    }
}

/// Searches for displays, and says what it found.
private struct DetectDisplaysButton: View {
    @Environment(DisplayStore.self) private var store

    @State private var isSearching = false
    @State private var result: String?

    var body: some View {
        HStack(spacing: 8) {
            if isSearching {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Looking for displays…")
            } else if let result {
                Label(result, systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Detect Displays") {
                Task { await search() }
            }
            .disabled(isSearching)
        }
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
            SettingsToggle(title: Text("Follow light and dark mode"), isOn: $dayNight.isEnabled)
            if dayNight.isEnabled, !store.displays.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text(verbatim: "")
                        Text(Appearance.light.title)
                        Text(Appearance.dark.title)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                    if store.usesOneBrightness, let display = store.displays.first {
                        levels(of: display, name: String(localized: "All displays"))
                    } else {
                        ForEach(store.displays) { display in
                            levels(of: display, name: display.name)
                        }
                    }
                }
                SettingsNote("To switch by time of day, set Appearance to Auto in System Settings.")
            }
        }
    }

    private func levels(of display: Display, name: String) -> some View {
        GridRow {
            // A long name would leave no room for the sliders.
            Text(name)
                .lineLimit(1)
                .frame(width: 72, alignment: .leading)
                .help(Text(verbatim: name))
            LevelSlider(name: name, display: display, appearance: .light)
            LevelSlider(name: name, display: display, appearance: .dark)
        }
    }
}

private struct LevelSlider: View {
    @Environment(DayNight.self) private var dayNight
    let name: String
    let display: Display
    let appearance: Appearance

    var body: some View {
        HStack(spacing: 4) {
            BrightnessSlider(
                title: Text(verbatim: "\(name), \(String(localized: appearance.title))"),
                range: dayNight.range(for: display),
                brightness: level
            )
            .controlSize(.small)
            BrightnessText(brightness: level.wrappedValue, showsOnlySymbol: true)
                .lineLimit(1)
                .frame(width: 38, alignment: .trailing)
        }
    }

    private var level: Binding<Double> {
        Binding {
            dayNight.level(for: display, in: appearance)
        } set: {
            dayNight.setLevel($0, for: display, in: appearance)
        }
    }
}

private struct BrightnessKeySettings: View {
    @Environment(DisplayStore.self) private var store
    @Environment(ShortcutCenter.self) private var center
    @AppStorage(Preferences.Key.brightnessKeyTarget) private var target = ShortcutTarget.displayWithPointer

    var body: some View {
        @Bindable var center = center

        SettingsSection("Brightness Keys") {
            // The symbols on the keys themselves. Not every keyboard has them on F1 and F2.
            SettingsToggle(
                title: Text("Use \(Image(systemName: "sun.min")) and \(Image(systemName: "sun.max"))"),
                isOn: $center.usesBrightnessKeys
            )
            .accessibilityLabel("Use the keyboard’s brightness keys")
            if center.usesBrightnessKeys {
                if !store.displays.isEmpty, store.leavesBrightnessKeysToMacOS {
                    if Edition.isLite {
                        SettingsNote("While a built-in or Apple display is connected, macOS handles the keys. Custom shortcuts still work.")
                    } else {
                        SettingsNote("If only displays that macOS controls are connected, macOS handles the keys.")
                    }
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
            SettingsToggle(title: Text("Use custom shortcuts"), isOn: $center.usesCustomShortcuts)
            if center.usesCustomShortcuts {
                ShortcutRow(title: "Decrease brightness", action: .decrease)
                ShortcutRow(title: "Increase brightness", action: .increase)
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
    let action: ShortcutCenter.Action

    var body: some View {
        SettingsRow(title: title) {
            ShortcutRecorder(action: action)
        }
        if center.unavailable.contains(action) {
            SettingsNote("Another app uses this shortcut. Choose a different one.")
        }
    }
}

private struct TargetPicker: View {
    let title: LocalizedStringKey
    @Binding var target: ShortcutTarget

    var body: some View {
        SettingsRow(title: title) {
            Picker(title, selection: $target) {
                Text("Display with the pointer").tag(ShortcutTarget.displayWithPointer)
                Text("All displays").tag(ShortcutTarget.allDisplays)
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

private struct GeneralSettings: View {
    @State private var loginStatus = LoginItem.status
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsMetrics.spacing) {
            SettingsToggle(title: Text("Open at login"), isOn: opensAtLogin)
            if loginStatus == .requiresApproval {
                SettingsNote("Turned off in System Settings")
                Button("Open System Settings…") { SMAppService.openSystemSettingsLoginItems() }
                    .controlSize(.small)
            } else if let loginError {
                Text(loginError)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, MenuMetrics.inset)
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

/// Where to get help, and what this version is. The links open in the browser and the mail app.
private struct SupportSettings: View {
    private static let website = URL(string: "https://lelle.dev/glowdial")!
    private static let privacyPolicy = URL(string: "https://lelle.dev/glowdial/privacy")!
    private static let newIssue = URL(string: "https://github.com/lelledev/glowdial/issues/new/choose")!

    /// An email that already says which version the person uses.
    private static var email: URL {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "support@lelle.dev"
        components.queryItems = [URLQueryItem(name: "subject", value: "\(Edition.name) \(Bundle.main.version)")]
        return components.url!
    }

    var body: some View {
        SettingsSection("Support") {
            SettingsRow(title: "Report a problem or an idea") {
                Link("GitHub", destination: Self.newIssue)
                Link("Email", destination: Self.email)
            }
            VStack(alignment: .leading, spacing: 1) {
                SettingsNote("\(Edition.name) \(Bundle.main.version). Never goes online, collects no data.")
                HStack(spacing: 12) {
                    Link(destination: Self.website) { Text(verbatim: "lelle.dev/glowdial") }
                    Link("Privacy Policy", destination: Self.privacyPolicy)
                }
                .font(.caption)
            }
        }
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
