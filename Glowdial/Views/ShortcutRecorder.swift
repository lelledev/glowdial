import Carbon.HIToolbox
import SwiftUI

/// A button that records the next key combination.
struct ShortcutRecorder: View {
    @Environment(ShortcutCenter.self) private var center
    let action: ShortcutCenter.Action

    @State private var monitor: Any?

    var body: some View {
        HStack {
            Button {
                monitor == nil ? startRecording() : stopRecording()
            } label: {
                Text(title).frame(minWidth: 100)
            }
            .accessibilityHint("Records a new shortcut. Press Escape to cancel.")

            Button {
                center.setShortcut(nil, for: action)
            } label: {
                Label("Remove Shortcut", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    // Larger than the symbol, so that it's easy to click.
                    .frame(width: 20, height: 20, alignment: .trailing)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .disabled(center.shortcuts[action] == nil || monitor != nil)
        }
        .onDisappear(perform: stopRecording)
    }

    private var title: String {
        if monitor != nil { return String(localized: "Type Shortcut…") }
        return center.shortcuts[action]?.label ?? String(localized: "Record Shortcut")
    }

    private func startRecording() {
        // Only one recorder can listen at a time.
        guard !center.isRecording else { return }
        center.isRecording = true
        // A local monitor sees only keys typed in this app, so it needs no permission.
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == kVK_Escape {
                stopRecording()
            } else if let shortcut = Shortcut(event) {
                center.setShortcut(shortcut, for: action)
                stopRecording()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stopRecording() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        center.isRecording = false
    }
}
