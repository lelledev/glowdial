import CoreGraphics
import Testing
@testable import DisplayControl

struct BrightnessStepTests {
    @Test(arguments: [
        (0.5, true, 0.5625), (0.5, false, 0.4375),
        (0.52, true, 0.5625), (0.52, false, 0.5),
        (1.0, true, 1.0), (0.0, false, 0.0),
        (0.56, true, 0.625), // 0.56 is what a 0–100 monitor stores for step 9
    ])
    func moves(from: Double, up: Bool, to: Double) {
        #expect(BrightnessStep.next(from: from, up: up) == to)
    }

    @Test func reachesBothEnds() {
        var value = 0.0
        for _ in 0..<16 { value = BrightnessStep.next(from: value, up: true) }
        #expect(value == 1)
        for _ in 0..<16 { value = BrightnessStep.next(from: value, up: false) }
        #expect(value == 0)
    }
}

struct ExtraDimmingTests {
    @Test func stepsGoOnBelowZero() {
        var value = 0.0625
        for expected in [0, -0.0625, -0.125, -0.1875, -0.25, -0.25] {
            value = BrightnessStep.next(from: value, up: false, minimum: ExtraDimming.minimum)
            #expect(value == expected)
        }
        for expected in [-0.1875, -0.125, -0.0625, 0, 0.0625] {
            value = BrightnessStep.next(from: value, up: true, minimum: ExtraDimming.minimum)
            #expect(value == expected)
        }
    }

    @Test func leavesThePictureAloneFromZeroUp() {
        #expect(ExtraDimming.pictureLevel(at: 1) == 1)
        #expect(ExtraDimming.pictureLevel(at: 0) == 1)
    }

    @Test func darkensThePictureDownToTheMinimum() {
        #expect(ExtraDimming.pictureLevel(at: ExtraDimming.minimum) == ExtraDimming.darkestPicture)
        #expect(ExtraDimming.pictureLevel(at: -1) == ExtraDimming.darkestPicture)
        let half = ExtraDimming.pictureLevel(at: ExtraDimming.minimum / 2)
        #expect(half > ExtraDimming.darkestPicture && half < 1)
    }
}

struct BrightnessGroupTests {
    // These fractions are exact in binary, so the results can be compared directly.
    private let group = BrightnessGroup(levels: [0.75, 0.5])

    @Test func keepsTheDifference() {
        #expect(group.levels(at: 0.75) == [0.75, 0.5])
        #expect(group.levels(at: 1) == [1, 0.75])
        #expect(group.levels(at: 0.5) == [0.5, 0.25])
    }

    @Test func getsTheDifferenceBackAfterReachingTheBottom() {
        #expect(group.levels(at: 0.125) == [0.125, 0])
        #expect(group.levels(at: 0) == [0, 0])
        #expect(group.levels(at: 0.75) == [0.75, 0.5])
    }

    @Test func startsExtraDimmingTogetherAtZero() {
        #expect(group.levels(at: 0.125) == [0.125, 0])
        #expect(group.levels(at: -0.125) == [-0.125, -0.125])
        #expect(group.levels(at: 0.75) == [0.75, 0.5])
    }

    @Test func keepsTheExtraDimmingThatADisplayHad() {
        let mixed = BrightnessGroup(levels: [0.5, -0.125])
        #expect(mixed.levels(at: 0.5) == [0.5, -0.125])
        #expect(mixed.levels(at: 0.25) == [0.25, -0.125])
        #expect(mixed.levels(at: 0) == [0, -0.125])

        let dimmed = BrightnessGroup(levels: [-0.0625, -0.125])
        #expect(dimmed.levels(at: -0.0625) == [-0.0625, -0.125])
        #expect(dimmed.levels(at: 0) == [0, -0.0625])
    }

    @Test func worksWithoutDisplays() {
        #expect(BrightnessGroup(levels: []).levels(at: 0.5).isEmpty)
    }
}

struct BrightnessScaleTests {
    @Test(arguments: [0, 0.3, 1]) func theFullScaleChangesNothing(level: Double) {
        #expect(BrightnessScale.full.level(at: level) == level)
        #expect(BrightnessScale.full.brightness(at: level) == level)
    }

    @Test func coversOnlyItsPartOfTheRange() {
        let scale = BrightnessScale(low: 0.2, high: 0.6)
        #expect(scale.level(at: 0) == 0.2)
        #expect(abs(scale.level(at: 0.5) - 0.4) < 0.0001)
        #expect(abs(scale.level(at: 1) - 0.6) < 0.0001)
        // Extra dimming keeps the backlight at the bottom of the scale.
        #expect(scale.level(at: ExtraDimming.minimum) == 0.2)
        // The monitor's own buttons can go outside the scale.
        #expect(scale.brightness(at: 0.1) == 0)
        #expect(scale.brightness(at: 0.9) == 1)
    }

    @Test(arguments: [UInt16(100), 80, 255]) func readsTheEndsThatItWrites(maximum: UInt16) {
        for scale in [BrightnessScale.full, BrightnessScale(low: 0.234, high: 0.777)] {
            for brightness in [0.0, 1] {
                let value = scale.value(at: brightness, maximum: maximum)
                #expect(scale.brightness(of: DDCReading(current: value, maximum: maximum)) == brightness)
            }
        }
    }

    @Test func theEndsNeverMeet() {
        #expect(BrightnessScale.full.setting(.low, to: 1).high == 1)
        #expect(abs(BrightnessScale.full.setting(.low, to: 1).low - 0.9) < 0.0001)
        let scale = BrightnessScale(low: 0.5, high: 1).setting(.high, to: 0)
        #expect(scale.low == 0.5)
        #expect(abs(scale.high - 0.6) < 0.0001)
        #expect(BrightnessScale(low: 2, high: -1).high <= 1)
    }
}

struct DisplayRoleTests {
    @Test func tellsTheRolesApart() {
        #expect(DisplayRole(mirrored: 0, isMain: true) == .main)
        #expect(DisplayRole(mirrored: 0, isMain: false) == .extended)
        #expect(DisplayRole(mirrored: 2, isMain: false) == .mirror(of: 2))
    }

    @Test func aMirrorOfTheMainDisplayIsAMirror() {
        #expect(DisplayRole(mirrored: 1, isMain: true) == .mirror(of: 1))
    }

    @Test func picksTheNameInTheRightLanguage() {
        let names = ["en_US": "Display", "sv_SE": "Skärm"]
        #expect(MirroringDisplay.preferredName(in: names, languages: ["sv-SE"]) == "Skärm")
        #expect(MirroringDisplay.preferredName(in: names, languages: ["en-GB"]) == "Display")
        #expect(MirroringDisplay.preferredName(in: [:], languages: ["en"]) == nil)
    }
}

struct BrightnessControllerTests {
    /// Glowdial Lite has no backlight control, so it must never claim that it can change one.
    @Test func dimsInSoftwareWithoutABacklight() async {
        let controller = BrightnessController()
        #expect(await controller.inspect([1]) == [DisplayStatus(id: 1, method: .software, brightness: nil)])
        #expect(await controller.ownLevel(of: 1) == nil)
        #expect(await !controller.setBrightness(1, of: 1, using: .system))
    }

    @Test func dimsThePictureInAnotherWay() async {
        await confirmation(expectedCount: 1) { dimmed in
            let controller = BrightnessController(dimPicture: { id, level in
                #expect(id == 1 && abs(level - 0.575) < 0.0001)
                dimmed()
            })
            #expect(await controller.setBrightness(0.5, of: 1, using: .software))
        }
    }

    /// Without the right order, Swift stops the app here, each time that it opens.
    @Test func findsMonitorsWithABacklight() async {
        let controller = BrightnessController { FakeBacklight() }
        #expect(await controller.inspect([1, 2], ignoring: [3]) == [
            DisplayStatus(id: 1, method: .system, brightness: 0.25),
            DisplayStatus(id: 2, method: .monitor, brightness: 0.5),
        ])
    }
}

/// Display 1 belongs to macOS, and every other one is a monitor at half its brightness.
private struct FakeBacklight: Backlight {
    private var monitors: [CGDirectDisplayID: DDCReading] = [:]

    func systemLevel(of id: CGDirectDisplayID) -> Double? { id == 1 ? 0.25 : nil }
    func setSystemLevel(_ level: Double, of id: CGDirectDisplayID) -> Bool { id == 1 }

    mutating func findMonitors(
        _ displays: [CGDirectDisplayID], ignoring ignored: [CGDirectDisplayID]
    ) -> [CGDirectDisplayID: DDCReading] {
        monitors = Dictionary(uniqueKeysWithValues: displays.map { ($0, DDCReading(current: 50, maximum: 100)) })
        return monitors
    }

    func readMonitor(_ id: CGDirectDisplayID) -> DDCReading? { monitors[id] }
    func setMonitor(_ id: CGDirectDisplayID, to value: UInt16) -> Bool { monitors[id] != nil }
}
