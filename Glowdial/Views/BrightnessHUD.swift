import AppKit
import DisplayControl
import SwiftUI

/// Shows the new brightness on the display that a shortcut changed, like the macOS volume pop-up.
final class BrightnessHUD {
    static let shared = BrightnessHUD()

    private var panels: [CGDirectDisplayID: NSPanel] = [:]
    private var hideTasks: [CGDirectDisplayID: Task<Void, Never>] = [:]
    /// A view next to the sliders in the menu. It's in a visible window only while they're on screen.
    fileprivate weak var sliders: NSView?

    private init() {}

    func show(_ display: Display) {
        // In the open menu, the sliders already show the change.
        guard sliders?.window?.isVisible != true else { return }
        guard let screen = NSScreen.screens.first(where: { $0.displayID == display.id }) else { return }

        // A new view each time, because the display may have been connected again.
        let panel = panels[display.id] ?? makePanel()
        panels[display.id] = panel
        let view = NSHostingView(rootView: HUDContent(display: display))
        panel.contentView = view
        panel.setContentSize(view.fittingSize)
        // Without this, the new view is sometimes empty in its first frame, and the pop-up flickers.
        view.layoutSubtreeIfNeeded()
        panel.setFrameTopLeftPoint(topLeft(for: view.fittingSize, on: screen))
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideTasks[display.id]?.cancel()
        hideTasks[display.id] = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }
            guard !Task.isCancelled else { return }
            panel.orderOut(nil)
        }
    }

    /// Hides the pop-up at once, on every display.
    func hide() {
        hideTasks.values.forEach { $0.cancel() }
        panels.values.forEach { $0.orderOut(nil) }
    }

    /// Under the app's icon in the menu bar, as macOS places the volume, or in the corner if there's no icon.
    private func topLeft(for size: NSSize, on screen: NSScreen) -> NSPoint {
        let corner = screen.visibleFrame.maxX - size.width
        var x = corner
        // The icon is as far from the right edge on every screen. macOS also keeps windows for it that are on no screen.
        let icons = NSApp.windows.filter { $0.className == "NSStatusBarWindow" }
        if let icon = icons.first(where: { $0.screen != nil }), let iconScreen = icon.screen {
            x = min(corner, screen.frame.maxX - (iconScreen.frame.maxX - icon.frame.midX) - size.width / 2)
        }
        return NSPoint(x: max(x, screen.visibleFrame.minX), y: screen.visibleFrame.maxY)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        return panel
    }
}

extension View {
    /// Shows key presses in these sliders instead of the pop-up while they're on screen, as macOS does for the volume.
    func replacesBrightnessHUD() -> some View {
        background(SlidersMarker())
            .onAppear { BrightnessHUD.shared.hide() }
    }
}

private struct SlidersMarker: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        BrightnessHUD.shared.sliders = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

/// A symbol and a bar, in the sizes of the macOS volume pop-up. It needs no name, because it's
/// on the display that it belongs to.
private struct HUDContent: View {
    let display: Display

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isExtraDim ? "moon.fill" : "sun.max.fill")
                .font(.system(size: 22))
                .foregroundStyle(isExtraDim ? AnyShapeStyle(Color.extraDimming) : AnyShapeStyle(.primary))
                // Both symbols take the same space, so that the bar doesn't move.
                .frame(width: 32)
            LevelBar(brightness: display.brightness)
        }
        .padding(.leading, 20)
        .padding(.trailing, 32)
        .frame(width: 308, height: 66)
        .glassEffect(.regular, in: .capsule)
        // The space under the menu bar, and room for the shadow on the other sides.
        .padding(.top, 10)
        .padding([.horizontal, .bottom], 12)
        .accessibilityElement()
        .accessibilityLabel("\(display.name) Brightness")
        .accessibilityValue(BrightnessText.words(for: display.brightness))
    }

    private var isExtraDim: Bool { display.brightness < 0 }
}

/// A thin bar with one segment for each step that the brightness keys move in.
/// Extra dimming has a bar of its own, with fewer and wider segments in another color.
private struct LevelBar: View {
    let brightness: Double

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<count, id: \.self) { segment in
                Rectangle()
                    .fill(color.opacity(0.22))
                    .overlay {
                        // Each segment fills by itself, so that a full one never spills into the next.
                        Rectangle()
                            .fill(color)
                            .scaleEffect(x: min(max(level * Double(count) - Double(segment), 0), 1), anchor: .leading)
                    }
            }
        }
        .clipShape(.capsule)
        .frame(height: 4)
    }

    private var isExtraDim: Bool { brightness < 0 }
    private var color: Color { isExtraDim ? .extraDimming : .primary }
    private var count: Int { isExtraDim ? ExtraDimming.steps : Int(BrightnessStep.count) }

    /// How much of the bar is filled. Below 0, it goes from full to empty again as the picture gets darker.
    private var level: Double {
        let level = isExtraDim ? 1 + brightness * BrightnessStep.count / Double(count) : brightness
        return min(max(level, 0), 1)
    }
}
