import SwiftUI

public struct AudioTabView: View {
    @ObservedObject var state: AppState
    @State private var showTuning = false

    private let columns = [
        GridItem(.flexible(), spacing: 7),
        GridItem(.flexible(), spacing: 7)
    ]

    private let themeColumns = [
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5)
    ]

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(
                text: "Music Visualizer",
                trailing: state.isAudioRunning ? state.audioParams.source.rawValue : nil
            )

            GlassCard(padding: 11) {
                VStack(alignment: .leading, spacing: 10) {
                    ModeHeaderRow(
                        title: state.isAudioRunning ? "Reacting to live audio" : "Sync lights to music & beats",
                        subtitle: "CoreAudio Tap · Auto-off on pause",
                        isOn: Binding(
                            get: { state.isAudioRunning },
                            set: { newVal in
                                if newVal != state.isAudioRunning {
                                    state.toggleAudioVisualizer()
                                }
                            }
                        )
                    )

                    // Live 12-bar frequency visualizer
                    HStack(alignment: .bottom, spacing: 3.5) {
                        ForEach(0..<12, id: \.self) { idx in
                            let val = state.isAudioRunning && idx < state.audioSpectrumBars.count
                                ? state.audioSpectrumBars[idx]
                                : 0.08
                            let ratio = Double(idx) / 11.0
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(hue: 0.55 - ratio * 0.48, saturation: 0.9, brightness: 1.0),
                                            Color(hue: 0.62 - ratio * 0.45, saturation: 0.85, brightness: 0.85)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(height: max(3, CGFloat(val) * 24))
                                .opacity(state.isAudioRunning ? 0.95 : 0.25)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 26, alignment: .bottom)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.22)))

                    if let err = state.audioError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(err)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            if state.audioParams.source == .systemAudio {
                                Button("Settings") {
                                    state.requestScreenPermissionAndOpenSettings()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.mini)
                            }
                        }
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
                    }

                    // 6 Visualizer Mode Tiles
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(AudioVisualizerStyle.allCases) { style in
                            let isSelected = state.audioParams.style == style
                            Button {
                                var p = state.audioParams
                                p.style = style
                                state.updateAudioParams(p)
                                if !state.isAudioRunning {
                                    state.setMode(.audio)
                                }
                            } label: {
                                HStack(spacing: 7) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: style.previewColors,
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 20, height: 20)
                                        Image(systemName: style.icon)
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                    Text(style.rawValue)
                                        .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.045))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(isSelected ? Color.accentColor.opacity(0.75) : Color.primary.opacity(0.06), lineWidth: 1)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .vorssaintHover(cornerRadius: 8)
                        }
                    }

                    Divider().opacity(0.3)

                    // Collapsible Tuning & Theme Disclosure
                    let themeEnabled = state.audioParams.style.supportsCustomTheme
                    Button {
                        showTuning.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: showTuning ? "chevron.down" : "chevron.right")
                                .font(.system(size: 9.5, weight: .bold))
                                .frame(width: 10)
                            Text("Tuning & Theme")
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            Text(themeEnabled ? state.audioParams.palette.rawValue : "Fixed Palette")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showTuning {
                        VStack(alignment: .leading, spacing: 9) {
                            // Source switcher
                            HStack(spacing: 5) {
                                ForEach(AudioInputSource.allCases) { src in
                                    let selected = state.audioParams.source == src
                                    Button {
                                        var p = state.audioParams
                                        p.source = src
                                        state.updateAudioParams(p, restartIfRunning: true)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: src == .systemAudio ? "speaker.wave.2.fill" : "mic.fill")
                                                .font(.system(size: 10))
                                            Text(src.rawValue)
                                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5.5)
                                        .background(Capsule().fill(selected ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.06)))
                                        .overlay(Capsule().strokeBorder(selected ? Color.accentColor.opacity(0.75) : Color.clear, lineWidth: 1))
                                        .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .vorssaintHover(cornerRadius: 12)
                                }
                            }

                            // Color theme 3-column wrapping grid (automatically disabled for fixed-palette styles)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text("Color Theme")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if !themeEnabled {
                                        Text("Locked by \(state.audioParams.style.rawValue)")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.tertiary)
                                    }
                                }

                                LazyVGrid(columns: themeColumns, spacing: 5) {
                                    ForEach(AudioColorPalette.allCases) { pal in
                                        let selected = themeEnabled && state.audioParams.palette == pal
                                        Button {
                                            var p = state.audioParams
                                            p.palette = pal
                                            state.updateAudioParams(p)
                                        } label: {
                                            HStack(spacing: 4) {
                                                Circle()
                                                    .fill(pal == .matchSolid ? state.solidColor.swiftUIColor : pal.swatchColor)
                                                    .frame(width: 7.5, height: 7.5)
                                                Text(pal.rawValue)
                                                    .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                                                    .lineLimit(1)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 5.5)
                                            .background(Capsule().fill(selected ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.055)))
                                            .overlay(Capsule().strokeBorder(selected ? Color.accentColor.opacity(0.75) : Color.primary.opacity(0.06), lineWidth: 0.9))
                                            .contentShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(!themeEnabled)
                                        .opacity(themeEnabled ? 1.0 : 0.36)
                                    }
                                }
                            }

                            CapsuleSlider(
                                title: "Audio Brightness Boost",
                                icon: "sun.max.fill",
                                value: Binding(
                                    get: { state.audioParams.resolvedBrightnessBoost },
                                    set: { var p = state.audioParams; p.brightnessBoost = $0; state.updateAudioParams(p) }
                                ),
                                range: 1.0...2.5,
                                tint: .yellow,
                                compact: true,
                                valueFormatter: { String(format: "%.2fx", $0) }
                            )

                            CapsuleSlider(
                                title: "Sensitivity",
                                icon: "dial.high.fill",
                                value: Binding(
                                    get: { state.audioParams.sensitivity },
                                    set: { var p = state.audioParams; p.sensitivity = $0; state.updateAudioParams(p) }
                                ),
                                range: 0.15...1.5,
                                tint: .pink,
                                compact: true,
                                valueFormatter: { String(format: "%.0f%%", $0 * 100) }
                            )

                            CapsuleSlider(
                                title: "Smoothness",
                                icon: "waveform.path",
                                value: Binding(
                                    get: { state.audioParams.smoothing },
                                    set: { var p = state.audioParams; p.smoothing = $0; state.updateAudioParams(p) }
                                ),
                                range: 0.10...0.88,
                                tint: .cyan,
                                compact: true
                            )

                            HStack {
                                Spacer()
                                Button {
                                    var defaults = AudioVisualizerParams()
                                    defaults.style = state.audioParams.style
                                    defaults.source = state.audioParams.source
                                    state.updateAudioParams(defaults)
                                } label: {
                                    Label("Reset to Defaults", systemImage: "arrow.counterclockwise")
                                        .font(.system(size: 10, weight: .medium))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                            .padding(.top, 2)
                        }
                        .padding(.top, 2)
                    }
                }
            }
        }
    }
}
