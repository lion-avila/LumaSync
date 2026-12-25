import SwiftUI
import AppKit

public struct ColorTabView: View {
    @ObservedObject var state: AppState
    @State private var copiedHex = false
    @State private var isEditingHex = false
    @State private var hexInput = ""

    private let whiteChips: [(label: String, kelvin: Double?, isPureWhite: Bool)] = [
        ("2700K", 2700, false),
        ("3500K", 3500, false),
        ("4500K", 4500, false),
        ("White", nil, true)
    ]

    private var isColorModeActive: Bool {
        state.isPowerOn && state.mode == .color
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Color & White")

            GlassCard(padding: 11) {
                VStack(alignment: .leading, spacing: 10) {
                    ModeHeaderRow(
                        title: isColorModeActive ? "Solid color active" : "Use solid color or white",
                        subtitle: state.isWhiteMode
                            ? (state.solidColor.hexString == "#FFFFFF" ? "Calibrated White" : "True White · \(Int(round(state.kelvin)))K")
                            : "Custom Color · \(state.solidColor.hexString)",
                        isOn: Binding(
                            get: { isColorModeActive },
                            set: { newVal in
                                if newVal != isColorModeActive {
                                    state.toggleColorMode()
                                }
                            }
                        )
                    )

                    // Quick True White pill chips (Vorssaint chip style)
                    HStack(spacing: 5) {
                        ForEach(whiteChips, id: \.label) { chip in
                            let isSelected: Bool = {
                                guard state.mode == .color && state.isWhiteMode else { return false }
                                if chip.isPureWhite {
                                    return state.solidColor.hexString == "#FFFFFF"
                                }
                                if let k = chip.kelvin {
                                    return abs(state.kelvin - k) < 120 && state.solidColor.hexString != "#FFFFFF"
                                }
                                return false
                            }()
                            let dotColor = chip.isPureWhite
                                ? Color.white
                                : RGBColor.fromKelvin(chip.kelvin ?? 4500).swiftUIColor

                            Button {
                                if chip.isPureWhite {
                                    state.kelvin = 6500
                                    state.setSolidColor(.white, isWhite: true)
                                } else if let k = chip.kelvin {
                                    state.setKelvin(k)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(dotColor)
                                        .frame(width: 9, height: 9)
                                        .overlay(Circle().strokeBorder(Color.black.opacity(0.25), lineWidth: 0.6))
                                    Text(chip.label)
                                        .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isSelected ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.06))
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(isSelected ? Color.accentColor.opacity(0.75) : Color.clear, lineWidth: 1)
                                )
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .vorssaintHover(cornerRadius: 12)
                        }
                    }

                    // Compact Kelvin warmth bar
                    CapsuleSlider(
                        title: "",
                        icon: "thermometer.sun.fill",
                        value: Binding(
                            get: { state.kelvin },
                            set: { state.setKelvin($0) }
                        ),
                        range: 1800...8000,
                        gradient: LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.54, blue: 0.16),
                                Color(red: 1.0, green: 0.88, blue: 0.72),
                                Color.white,
                                Color(red: 0.78, green: 0.89, blue: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        compact: true
                    )

                    Divider().opacity(0.3)

                    // Smooth 2D Spectrum Pad
                    SpectrumColorPad(
                        color: Binding(
                            get: { state.solidColor },
                            set: { state.setSolidColor($0, isWhite: false) }
                        )
                    )
                    .frame(height: 86)

                    // Favorites Row + Clickable Hex Badge + Save (+)
                    HStack(spacing: 6) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(state.favoriteSwatches) { fav in
                                    let rgb = RGBColor(hex: fav.hex)
                                    let isMatch = state.mode == .color && state.solidColor.hexString == rgb.hexString
                                    Button {
                                        state.applyFavorite(fav)
                                    } label: {
                                        Circle()
                                            .fill(rgb.swiftUIColor)
                                            .frame(width: 20, height: 20)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(Color.white.opacity(isMatch ? 0.95 : 0.25), lineWidth: isMatch ? 2 : 0.8)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .help("\(fav.name) — Right-click to remove")
                                    .contextMenu {
                                        Button("Remove Favorite", role: .destructive) {
                                            state.removeFavorite(fav)
                                        }
                                    }
                                }

                                // 1-click Save current color as favorite (+)
                                Button {
                                    state.saveCurrentAsFavorite()
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 20, height: 20)
                                        .background(Circle().fill(Color.primary.opacity(0.08)))
                                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75))
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Save current color to favorites")
                            }
                        }

                        // Clickable Hex Copy / Edit Pill
                        if isEditingHex {
                            TextField("#FFFFFF", text: $hexInput, onCommit: {
                                let trimmed = hexInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                if trimmed.count >= 6 {
                                    state.setSolidColor(RGBColor(hex: trimmed), isWhite: false)
                                }
                                isEditingHex = false
                            })
                            .textFieldStyle(.plain)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .frame(width: 64)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.10)))
                        } else {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(state.solidColor.hexString, forType: .string)
                                copiedHex = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                                    copiedHex = false
                                }
                            } label: {
                                Text(copiedHex ? "Copied" : state.solidColor.hexString)
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(copiedHex ? Color.green : .secondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3.5)
                                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help("Click to copy hex · Double-click to edit")
                            .simultaneousGesture(
                                TapGesture(count: 2).onEnded {
                                    hexInput = state.solidColor.hexString
                                    isEditingHex = true
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}

/// Smooth 2D Hue × Saturation touch pad powered by native AppKit mouse tracking.
private struct SpectrumColorPad: View {
    @Binding var color: RGBColor

    var body: some View {
        let hsb = color.hsb

        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)

            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [
                        Color(hue: 0.00, saturation: 1, brightness: 1),
                        Color(hue: 0.16, saturation: 1, brightness: 1),
                        Color(hue: 0.33, saturation: 1, brightness: 1),
                        Color(hue: 0.50, saturation: 1, brightness: 1),
                        Color(hue: 0.66, saturation: 1, brightness: 1),
                        Color(hue: 0.83, saturation: 1, brightness: 1),
                        Color(hue: 1.00, saturation: 1, brightness: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                LinearGradient(
                    colors: [Color.white, Color.white.opacity(0.0)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(color.swiftUIColor)
                    .frame(width: 15, height: 15)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                    .position(
                        x: min(w - 8, max(8, hsb.hue * w)),
                        y: min(h - 8, max(8, hsb.saturation * h))
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
            )
            .overlay(
                InteractiveDragOverlay { nx, ny, _ in
                    color = RGBColor(hue: nx, saturation: ny, brightness: 1.0)
                }
            )
        }
    }
}
