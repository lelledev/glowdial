import DisplayControl
import SwiftUI

/// The panel that opens from the menu bar. It shows the sliders, or the settings in their place.
struct MenuContent: View {
    @Environment(DisplayStore.self) private var store
    @Environment(ShortcutCenter.self) private var center
    @Environment(DayNight.self) private var dayNight
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    @State private var showsSettings = false
    /// The height of the page. It only changes when the page does, so it stays when the menu closes.
    @State private var height: CGFloat?
    /// The menu opens at its full height, and only moves after that.
    @State private var isOpen = false

    private static let motion = Animation.smooth(duration: 0.25)

    var body: some View {
        ZStack(alignment: .top) {
            if showsSettings {
                SettingsPage {
                    // Not when the page is gone, because it takes a moment to move away.
                    store.stopPreview()
                    showsSettings = false
                }
                .transition(pageTransition(from: .trailing))
            } else {
                BrightnessPage { showsSettings = true }
                    .transition(pageTransition(from: .leading))
            }
        }
        .padding(MenuMetrics.highlightMargin)
        .frame(width: MenuMetrics.width)
        .animation(Self.motion, value: layout)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { newHeight in
            withAnimation(isOpen ? Self.motion : nil) { height = newHeight }
        }
        .modifier(AnimatedHeight(height: isOpen ? height : nil))
        // The menu hangs from the menu bar, so only its bottom edge moves.
        .windowResizeAnchor(.topLeading)
        .onAppear { isOpen = true }
        .onDisappear(perform: showSliders)
    }

    /// Everything that changes which rows the menu shows, and so its height.
    private var layout: [AnyHashable] {
        [
            showsSettings, store.isLoading, store.connected.map(\.id), store.displays.map(\.id),
            store.usesOneBrightness, store.matchesDisplays, store.allowsExtraDimming, dayNight.isEnabled,
            center.usesBrightnessKeys, center.usesCustomShortcuts, Edition.updater?.newVersion,
        ]
    }

    /// The settings are to the right of the sliders, so each page leaves the way it came.
    private func pageTransition(from edge: Edge) -> AnyTransition {
        reducesMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    /// The menu always opens with the sliders. It's closed when this runs, so nothing should move.
    private func showSliders() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            showsSettings = false
            isOpen = false
        }
    }
}

/// Gives the menu every height between the old one and the new one. The window takes the height
/// of its content in each frame, and a plain `frame` goes to the new height at once.
private struct AnimatedHeight: ViewModifier, Animatable {
    var height: CGFloat?

    var animatableData: CGFloat {
        get { height ?? 0 }
        set { if height != nil { height = newValue } }
    }

    func body(content: Content) -> some View {
        // Whole points, so that the last bit of the animation doesn't show as a late step.
        content.frame(height: height?.rounded(), alignment: .top)
    }
}

private struct BrightnessPage: View {
    @Environment(DisplayStore.self) private var store
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Brightness")
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, MenuMetrics.inset)
                .padding(.top, 8)
                .padding(.bottom, 3)

            if store.isLoading {
                ProgressView("Looking for displays…")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, MenuMetrics.inset)
                    .padding(.vertical, 8)
            } else if store.displays.isEmpty {
                Text("No displays to change. You can turn them on in Settings.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, MenuMetrics.inset)
                    .padding(.vertical, 8)
            } else if store.usesOneBrightness, store.displays.count > 1 {
                BrightnessControl(
                    name: String(localized: "All displays"),
                    symbol: "display.2",
                    range: store.sharedRange,
                    brightness: sharedBrightness
                )
                .modifier(MenuHighlight())
            } else {
                ForEach(store.displays) { display in
                    DisplayRow(display: display)
                }
            }
            MenuSeparator()

            if let updater = Edition.updater, let version = updater.newVersion {
                Button("Update to Version \(version)…") { updater.check() }
                    .buttonStyle(MenuRowButtonStyle())
            }

            Button("\(Edition.name) Settings…", action: openSettings)
                .keyboardShortcut(",")
                .buttonStyle(MenuRowButtonStyle())

            Button("Quit \(Edition.name)") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
            .buttonStyle(MenuRowButtonStyle())
        }
        .replacesBrightnessHUD()
        .task { await store.refreshSystemBrightness() }
    }

    private var sharedBrightness: Binding<Double> {
        Binding {
            store.sharedBrightness
        } set: {
            store.setSharedBrightness($0)
        }
    }
}

private struct DisplayRow: View {
    @Environment(DisplayStore.self) private var store
    let display: Display

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BrightnessControl(
                name: display.name, role: display.role, symbol: "display",
                range: store.range(of: display), brightness: brightness
            )

            if display.method == .software, !Edition.isLite {
                Text("Dimmed in software. This monitor doesn’t accept brightness commands.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, MenuMetrics.inset)
                    .padding(.bottom, 6)
            }
        }
        // Everything about a display lights up together, also its slider.
        .modifier(MenuHighlight())
    }

    private var brightness: Binding<Double> {
        Binding {
            display.brightness
        } set: {
            store.setBrightness($0, of: display)
        }
    }
}

/// A display with its percentage, and a slider under it.
private struct BrightnessControl: View {
    let name: String
    var role: DisplayRole?
    let symbol: String
    let range: ClosedRange<Double>
    @Binding var brightness: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: symbol)
                DisplayName(name: name, role: role)
                Spacer()
                BrightnessText(brightness: brightness)
            }
            .padding(.horizontal, MenuMetrics.inset)
            .frame(height: MenuMetrics.rowHeight)

            BrightnessSlider(title: Text("\(name) Brightness"), range: range, brightness: $brightness, hasSymbols: true)
                // The mark for extra dimming makes a slider taller, but the rows stay where they are.
                .frame(height: 20)
                .padding(.horizontal, MenuMetrics.inset)
        }
        .padding(.bottom, 3)
    }
}

/// The name of a display, followed by how macOS uses it.
struct DisplayName: View {
    @Environment(DisplayStore.self) private var store
    let name: String
    let role: DisplayRole?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(name)
                .layoutPriority(1)
            if let role {
                title(of: role)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        // A toggle takes its label from one element, so VoiceOver would leave out the role.
        .accessibilityElement(children: .combine)
    }

    private func title(of role: DisplayRole) -> Text {
        switch role {
        case .main: Text("Main")
        case .extended: Text("Extended")
        case .mirror(let id):
            if let original = store.connected.first(where: { $0.id == id }) {
                Text("Mirror of \(original.name)")
            } else {
                Text("Mirror")
            }
        }
    }
}
