import AppKit

/// Makes the picture of displays darker with a black, see-through window on top of everything.
///
/// Only for Macs on which macOS accepts new color tables but doesn't show them. Elsewhere color tables
/// are better: they also darken the pointer, and they leave screenshots alone.
final class DimmingOverlay {
    static let shared = DimmingOverlay()

    /// Whether this Mac needs it. macOS says that the color tables work, so only the chip tells.
    /// See https://developer.apple.com/forums/thread/819331
    nonisolated static let isNeeded = ["Apple M5 Pro", "Apple M5 Max", "Apple A18 Pro"].contains(chip)

    private var windows: [CGDirectDisplayID: NSWindow] = [:]

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { DimmingOverlay.shared.followScreens() }
        }
    }

    /// Does the same as `setLevel` from any thread. The main queue keeps the order of the changes.
    @Sendable nonisolated static func dim(_ id: CGDirectDisplayID, to level: Double) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { shared.setLevel(level, of: id) }
        }
    }

    /// - Parameter level: The signal level of white, from 0 to 1. At 1 there's no window.
    func setLevel(_ level: Double, of id: CGDirectDisplayID) {
        guard level < 1 else {
            windows.removeValue(forKey: id)?.orderOut(nil)
            return
        }
        let window = windows[id] ?? makeWindow()
        windows[id] = window
        window.alphaValue = 1 - level
        followScreens()
    }

    /// Keeps each window on its display. A display that is gone, or mirrors another one, shows none.
    private func followScreens() {
        for (id, window) in windows {
            if let screen = NSScreen.screens.first(where: { $0.displayID == id }) {
                window.setFrame(screen.frame, display: true)
                window.orderFrontRegardless()
            } else {
                window.orderOut(nil)
            }
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        // Above the brightness pop-up and full-screen apps.
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .black
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        return window
    }

    private nonisolated static var chip: String {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 else { return "" }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 else { return "" }
        return String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    }
}
