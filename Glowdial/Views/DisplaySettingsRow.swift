import DisplayControl
import SwiftUI

/// A connected display in the settings: its name, which the person can change, and whether the app uses it.
struct DisplaySettingsRow: View {
    @Environment(DisplayStore.self) private var store
    let display: ConnectedDisplay

    @State private var isRenaming = false
    @State private var newName = ""
    @FocusState private var isFieldFocused: Bool
    @State private var fieldFrame = CGRect.zero
    @State private var clickMonitor: Any?

    var body: some View {
        if isRenaming {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: "display", isOn: isUsed.wrappedValue)
                nameField
            }
            .padding(.horizontal, MenuMetrics.inset)
            .frame(height: MenuMetrics.rowHeight)
        } else {
            MenuToggle(symbol: "display", note: isDimmedInSoftware ? "Dimmed in software" : nil, isOn: isUsed) {
                DisplayName(name: display.name, role: display.role)
                    // Room for the pencil.
                    .padding(.trailing, 28)
            } accessory: {
                renameButton
            }
        }
    }

    private var renameButton: some View {
        Button(action: startRenaming) {
            Label("Rename \(display.name)", systemImage: "pencil")
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
                // Larger than the symbol, so that it's easy to click.
                .frame(width: 20, height: 20, alignment: .trailing)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help("Rename")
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

    /// Text and buttons don't take the focus from the field, so a click on them has to end the renaming.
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
