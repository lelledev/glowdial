import AppIntents

/// Makes brightness available in Shortcuts, Spotlight and Siri.
struct SetBrightnessIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Display Brightness"
    static let description = IntentDescription("Sets the brightness of one display, or of all displays.")

    @Parameter(title: "Brightness", description: "From 0 to 100 percent.", inclusiveRange: (0, 100))
    var percent: Int

    @Parameter(title: "Display", description: "Leave empty to change all displays.")
    var display: DisplayEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Set brightness to \(\.$percent)%") {
            \.$display
        }
    }

    @MainActor func perform() async throws -> some IntentResult {
        let store = DisplayStore.shared
        await store.waitUntilLoaded()
        if let display, !store.displays.contains(where: { $0.uuid == display.id }) {
            throw BrightnessIntentError.displayNotConnected(display.name)
        }
        for item in store.displays where display == nil || item.uuid == display?.id {
            store.setBrightness(Double(percent) / 100, of: item)
        }
        return .result()
    }
}

enum BrightnessIntentError: Error, CustomLocalizedStringResourceConvertible {
    case displayNotConnected(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .displayNotConnected(let name): "“\(name)” isn’t connected."
        }
    }
}

struct DisplayEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Display"
    static let defaultQuery = DisplayQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    @MainActor init(_ display: Display) {
        id = display.uuid
        name = display.name
    }
}

struct DisplayQuery: EntityQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [DisplayEntity] {
        await DisplayStore.shared.waitUntilLoaded()
        return DisplayStore.shared.displays.filter { identifiers.contains($0.uuid) }.map(DisplayEntity.init)
    }

    @MainActor func suggestedEntities() async throws -> [DisplayEntity] {
        await DisplayStore.shared.waitUntilLoaded()
        return DisplayStore.shared.displays.map(DisplayEntity.init)
    }
}

struct GlowdialShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SetBrightnessIntent(),
            phrases: ["Set display brightness with \(.applicationName)"],
            shortTitle: "Set Brightness",
            systemImageName: "sun.max"
        )
    }
}
