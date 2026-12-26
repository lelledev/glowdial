import DisplayControl
import SwiftUI

/// A slider for a brightness. Below 0 is extra dimming, which must never look like normal brightness:
/// it's on the other side of a mark, and has its own color, symbol and words.
struct BrightnessSlider: View {
    let title: Text
    let range: ClosedRange<Double>
    @Binding var brightness: Double
    /// Whether a symbol marks each end, as in the menus of macOS. Small sliders have no room for them.
    var hasSymbols = false

    var body: some View {
        HStack(spacing: 6) {
            if hasSymbols {
                if hasExtraDimming {
                    symbol("moon.fill", style: brightness < 0 ? AnyShapeStyle(Color.extraDimming) : Self.symbolStyle)
                        .help("Extra dim")
                } else {
                    symbol("sun.min.fill")
                }
            }
            labeledSlider
            if hasSymbols { symbol("sun.max.fill") }
        }
    }

    /// As dark as the speakers next to the slider in the Sound menu.
    private static let symbolStyle = AnyShapeStyle(.primary.opacity(0.75))

    private var hasExtraDimming: Bool { range.lowerBound < 0 }

    private func symbol(_ name: String, style: AnyShapeStyle = symbolStyle) -> some View {
        Image(systemName: name)
            .foregroundStyle(style)
            // The same width for each, so that all sliders in the menu start and end at the same place.
            .frame(width: 14)
            .accessibilityHidden(true)
    }

    private var labeledSlider: some View {
        slider
            .labelsHidden()
            .tint(brightness < 0 ? .extraDimming : nil)
            .accessibilityValue(BrightnessText.words(for: brightness))
            // The mark at 0 is under the track, which moves the track a point above the slider's center.
            .offset(y: hasExtraDimming ? 1 : 0)
    }

    @ViewBuilder private var slider: some View {
        if hasExtraDimming {
            // The track fills from 0, so extra dimming goes the other way.
            Slider(value: snapping, in: range, neutralValue: 0) {
                title
            } ticks: {
                SliderTick(0.0)
            }
        } else {
            Slider(value: $brightness, in: range) { title }
        }
    }

    /// Holds the slider at 0 for a moment, so that extra dimming doesn't start by accident.
    private var snapping: Binding<Double> {
        Binding {
            brightness
        } set: {
            brightness = abs($0) < 0.02 ? 0 : $0
        }
    }
}

/// A brightness in percent, or a moon and "Extra dim" below 0.
struct BrightnessText: View {
    let brightness: Double
    /// For places without room for the words.
    var showsOnlySymbol = false

    var body: some View {
        if brightness < 0 {
            HStack(spacing: 4) {
                Image(systemName: "moon.fill")
                if !showsOnlySymbol { Text("Extra dim") }
            }
            .foregroundStyle(Color.extraDimming)
            .accessibilityElement()
            .accessibilityLabel(Self.words(for: brightness))
        } else {
            Text(brightness, format: .percent.precision(.fractionLength(0)))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    static func words(for brightness: Double) -> Text {
        brightness < 0 ? Text("Extra dim") : Text(brightness, format: .percent.precision(.fractionLength(0)))
    }
}

extension Color {
    /// The color of everything that shows extra dimming.
    static let extraDimming = Color.indigo
}
