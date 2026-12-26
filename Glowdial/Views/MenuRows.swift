import SwiftUI

// The parts of a menu that looks like the Sound menu in the macOS menu bar. All sizes are measured there.

enum MenuMetrics {
    static let width: CGFloat = 308
    /// The space around the highlight of a row, and the space inside it. Together they're the margin of the text.
    static let highlightMargin: CGFloat = 5
    static let inset: CGFloat = 9
    static let highlightRadius: CGFloat = 10
    static let iconSize: CGFloat = 26
    static let iconSpacing: CGFloat = 8
    /// The height of a row with an icon.
    static let rowHeight: CGFloat = 32
    /// Where the text next to an icon starts, from the edge of the highlight.
    static let textInset = inset + iconSize + iconSpacing
}

struct MenuSeparator: View {
    var body: some View {
        Divider()
            .padding(.horizontal, MenuMetrics.inset)
            .padding(.vertical, MenuMetrics.highlightMargin)
    }
}

/// The gray title of a group of rows.
struct MenuHeading: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.callout.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .frame(height: 22)
            .padding(.horizontal, MenuMetrics.inset)
    }
}

/// A symbol in a circle, which is filled with color when something is on.
struct MenuIcon: View {
    let symbol: String
    var isOn = false

    var body: some View {
        Image(systemName: symbol)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .frame(width: MenuMetrics.iconSize, height: MenuMetrics.iconSize)
            .background {
                if isOn { Circle().fill(.tint) } else { MenuFill(shape: Circle()) }
            }
            .accessibilityHidden(true)
    }
}

/// A row that turns something on or off. The icon shows which of the two it is.
struct MenuToggle<Label: View, Accessory: View>: View {
    let symbol: String
    var note: LocalizedStringKey?
    @Binding var isOn: Bool
    @ViewBuilder let label: Label
    /// A control of its own at the end of the row.
    @ViewBuilder let accessory: Accessory

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: MenuMetrics.iconSpacing) {
                MenuIcon(symbol: symbol, isOn: isOn)
                text
            }
            .padding(.vertical, note == nil ? 0 : 4)
        }
        .buttonStyle(MenuRowButtonStyle(height: MenuMetrics.rowHeight))
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { text }
        }
        .overlay(alignment: .trailing) {
            accessory.padding(.trailing, MenuMetrics.inset)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 1) {
            label.lineLimit(1)
            if let note { SettingsNote(note) }
        }
    }
}

extension MenuToggle where Accessory == EmptyView {
    init(symbol: String, note: LocalizedStringKey? = nil, isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.init(symbol: symbol, note: note, isOn: isOn, label: label, accessory: { EmptyView() })
    }
}

/// One of several choices. The current one has a checkmark.
struct MenuChoice: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MenuMetrics.iconSpacing) {
                Image(systemName: "checkmark")
                    .fontWeight(.medium)
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: MenuMetrics.iconSize)
                    .accessibilityHidden(true)
                Text(title)
            }
        }
        .buttonStyle(MenuRowButtonStyle(height: 26))
        // The highlight is a bit taller than the row.
        .padding(.vertical, -1)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Makes a button look like an item in a Mac menu.
struct MenuRowButtonStyle: ButtonStyle {
    var height: CGFloat = 22

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, MenuMetrics.inset)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
            .modifier(MenuHighlight(isPressed: configuration.isPressed))
    }
}

/// Lights up a row while the pointer is over it.
struct MenuHighlight: ViewModifier {
    var isPressed = false

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background {
                if isHovered || isPressed { MenuFill(shape: shape, isStrong: isPressed) }
            }
            .contentShape(shape)
            .background(PointerArea { isHovered = $0 })
            // The menu can close with the pointer still over the row.
            .onDisappear { isHovered = false }
    }

    private var shape: some Shape { .rect(cornerRadius: MenuMetrics.highlightRadius) }
}

/// The gray behind icons and highlighted rows. It's plain black or white, because the material of the
/// menu makes `.primary` so faint that nobody sees it.
private struct MenuFill<S: Shape>: View {
    @Environment(\.colorScheme) private var colorScheme
    let shape: S
    var isStrong = false

    var body: some View {
        let color = colorScheme == .dark ? Color.white : .black
        shape.fill(color.opacity((colorScheme == .dark ? 0.1 : 0.08) * (isStrong ? 2 : 1)))
    }
}

/// Tells when the pointer enters and leaves. In the window of a menu bar item, `onHover` usually
/// says nothing (macOS 27.3), although macOS reports the pointer to that window.
private struct PointerArea: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> PointerView { PointerView() }

    func updateNSView(_ view: PointerView, context: Context) {
        view.onChange = onChange
    }

    final class PointerView: NSView {
        var onChange: ((Bool) -> Void)?

        override init(frame: NSRect) {
            super.init(frame: frame)
            addTrackingArea(NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
            ))
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func mouseEntered(with event: NSEvent) { onChange?(true) }
        override func mouseExited(with event: NSEvent) { onChange?(false) }
    }
}
