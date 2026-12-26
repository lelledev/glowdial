import SwiftUI

@main
struct GlowdialApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra(Edition.name, systemImage: "sun.max") {
            MenuContent()
                .environment(DisplayStore.shared)
                .environment(ShortcutCenter.shared)
                .environment(DayNight.shared)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DisplayStore.shared.start()
        ShortcutCenter.shared.start()
        DayNight.shared.start()
    }

    /// Quitting puts the displays back as they were.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // When the person logs out or restarts, the brightness stays.
        let event = NSAppleEventManager.shared().currentAppleEvent
        if event?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) != nil { return .terminateNow }

        let undoing = Task {
            await DisplayStore.shared.undoChanges()
            quit()
        }
        // A monitor that doesn't answer must not keep the app open.
        Task {
            try? await Task.sleep(for: .seconds(3))
            undoing.cancel()
            quit()
        }
        return .terminateLater
    }

    private var hasQuit = false

    private func quit() {
        guard !hasQuit else { return }
        hasQuit = true
        // Also when a monitor didn't answer in time.
        Preferences.removeCurrentBrightness()
        NSApp.reply(toApplicationShouldTerminate: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Undo software dimming, so that quitting never leaves a screen dark. This resets
        // every display, so skip it if another app may be the one that dimmed them.
        if DisplayStore.shared.hasDimmedInSoftware { CGDisplayRestoreColorSyncSettings() }
    }
}
