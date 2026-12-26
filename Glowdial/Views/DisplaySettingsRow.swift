import DisplayControl
import SwiftUI

/// A connected display in the settings: its name, which the person can change, and a switch to use it.
struct DisplaySettingsRow: View {
    @Environment(DisplayStore.self) private var store
    let display: ConnectedDisplay

    @State private var isRenaming = false
    @State private var newName = ""
    @FocusState private var isFieldFocused: Bool
    @State private var fieldFrame = CGRect.zero
    @State private var clickMonitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if isRenaming { nameField } else { nameWithButton }
                if isDimmedInSoftware { SettingsNote("Dimmed in software") }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Toggle(isOn: isUsed) {
                DisplayName(name: display.name, role: display.role)
            }
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
        .frame(minHeight: SettingsMetrics.rowHeight)
    }

    private var nameWithButton: some View {
        HStack(spacing: 2) {
            DisplayName(name: display.name, role: display.role)
                // The switch has the same label.
                .accessibilityHidden(true)
            Button(action: startRenaming) {
                Label("Rename \(display.name)", systemImage: "pencil")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    // Larger than the symbol, so that it's easy to click.
                    .frame(width: 20, height: 20)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .help("Rename")
        }
    }

    private var nameField: some View {
        // The placeholder is the name that comes back when the field is empty.
        TextField(text: $newName, prompt: Text(verbatim: display.modelName)) {
            Text("Rename \(display.name)")
        }
        .labelsHidden()
        .accessibilityLabel("Rename \(display.name)")
        .textFieldStyle(.roundedBorder)
        .controlSize(.small)
        // The field is a point taller than the row, which would move everything under it.
        .frame(height: SettingsMetrics.rowHeight)
        .focused($isFieldFocused)
        .onSubmit(finishRenaming)
        .onExitCommand { isRenaming = false }
        .task {
            // The field can't always take the focus as soon as it appears, for example with VoiceOver.
            while !isFieldFocused, !Task.isCancelled {
                isFieldFocused = true
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
        .onChange(of: isFieldFocused) { _, isFocused in
            if !isFocused { finishRenaming() }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { fieldFrame = $0 }
        .onAppear(perform: watchClicks)
        .onDisappear {
            clickMonitor.map(NSEvent.removeMonitor)
            clickMonitor = nil
            finishRenaming()
        }
    }

    /// Text and switches don't take the focus from the field, so a click on them has to end the renaming.
    private func watchClicks() {
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            if let height = event.window?.contentView?.bounds.height {
                let point = CGPoint(x: event.locationInWindow.x, y: height - event.locationInWindow.y)
                if !fieldFrame.contains(point) { finishRenaming() }
            }
            return event
        }
    }

    private func startRenaming() {
        newName = display.name
        isRenaming = true
    }

    /// Escape ends the renaming first, so then there's nothing to save.
    private func finishRenaming() {
        guard isRenaming else { return }
        isRenaming = false
        store.rename(display, to: newName)
    }

    private var isUsed: Binding<Bool> {
        Binding {
            !store.isIgnored(display)
        } set: {
            store.setIgnored(!$0, display)
        }
    }

    private var isDimmedInSoftware: Bool {
        // Glowdial Lite dims every display this way, so there it says nothing.
        !Edition.isLite && store.displays.contains { $0.uuid == display.uuid && $0.method == .software }
    }
}
