import Observation
import Sparkle

/// Updates Glowdial from its releases on GitHub. This file belongs only to the Glowdial target,
/// so that Glowdial Lite doesn't contain Sparkle.
///
/// The second time that Glowdial opens, Sparkle asks if it can look for updates by itself.
@Observable
final class SparkleUpdater: NSObject, Updater {
    private(set) var newVersion: String?
    private(set) var isRelaunching = false

    @ObservationIgnored private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: self, userDriverDelegate: self
    )

    var checksAutomatically: Bool {
        get {
            access(keyPath: \.checksAutomatically)
            return controller.updater.automaticallyChecksForUpdates
        }
        set {
            withMutation(keyPath: \.checksAutomatically) {
                controller.updater.automaticallyChecksForUpdates = newValue
            }
        }
    }

    func start() {
        controller.startUpdater()
    }

    func check() {
        controller.checkForUpdates(nil)
    }
}

extension SparkleUpdater: SPUUpdaterDelegate {
    func updaterWillRelaunchApplication(_ updater: SPUUpdater) {
        isRelaunching = true
    }
}

/// Sparkle shows its window only when Glowdial has just opened, or when the person asks. At other times
/// the menu shows the new version, because a window would open behind those of other apps.
extension SparkleUpdater: SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        if !handleShowingUpdate { newVersion = update.displayVersionString }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        newVersion = nil
    }

    func standardUserDriverWillFinishUpdateSession() {
        newVersion = nil
    }
}
