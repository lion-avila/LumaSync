import SwiftUI

public struct SyncTabView: View {
    @ObservedObject var state: AppState
    @State private var showFineTune = false

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(
                text: "Ambient Screen Sync",
                trailing: state.isSyncRunning ? "\(Int(round(state.liveSyncFPS))) FPS" : nil
            )

            GlassCard(padding: 11) {
                VStack(alignment: .leading, spacing: 10) {
                    ModeHeaderRow(
                        title: state.isSyncRunning ? "Syncing screen edges live" : "Match colors to your screen",
                        subtitle: "60 FPS ScreenCaptureKit · Anti-shimmer",
                        isOn: Binding(
                            get: { state.isSyncRunning },
                            set: { newVal in
                                if newVal != state.isSyncRunning {
                                    state.toggleScreenSync()
                                }
                            }
                        )
                    )

                    if !state.hasScreenPermission || state.syncError != nil {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .foregroundStyle(.orange)
                            Text(state.syncError ?? "Screen Recording permission is needed.")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button("Grant") {
                                state.requestScreenPermissionAndOpenSettings()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
                    }

                    // Mode Chips (Vorssaint pill row)
                    HStack(spacing: 5) {
                        ForEach(SyncSamplingMode.allCases) { mode in
                            let selected = state.syncParams.mode == mode
                            Button {
                                var p = state.syncParams
                                p.mode = mode
                                state.updateSyncParams(p)
                            } label: {
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(selected ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.06))
                                    )
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor.opacity(0.75) : Color.clear, lineWidth: 1)
                                    )
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .vorssaintHover(cornerRadius: 12)
                        }
                    }

                    // Monitor Selector Row
                    HStack {
                        Text("Monitor")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.selectedDisplayID ?? state.availableDisplays.first?.id ?? 0 },
                            set: { state.selectDisplay($0) }
                        )) {
                            if state.availableDisplays.isEmpty {
                                Text("Primary Display").tag(CGDirectDisplayID(0))
                            } else {
                                ForEach(state.availableDisplays) { disp in
                                    Text(disp.name).tag(disp.id)
                                }
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(maxWidth: 185)

                        Button {
                            Task { await state.refreshDisplays() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(4)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Refresh Displays")
                    }

                    Divider().opacity(0.3)

                    // Collapsible Fine-Tune Disclosure (Vorssaint '> Options' style!)
                    Button {
                        showFineTune.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: showFineTune ? "chevron.down" : "chevron.right")
                                .font(.system(size: 9.5, weight: .bold))
                                .frame(width: 10)
                            Text("Fine-Tune")
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            Text("\(state.syncParams.targetFPS >= 50 ? "60" : "30") FPS · Blur \(Int(round(state.syncParams.resolvedEdgeBlur * 100)))%")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showFineTune {
                        VStack(spacing: 9) {
                            HStack {
                                Text("Capture Rate")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Picker("", selection: Binding(
                                    get: { state.syncParams.targetFPS >= 50 ? 60 : 30 },
                                    set: {
                                        var p = state.syncParams
                                        p.targetFPS = $0
                                        state.updateSyncParams(p)
                                    }
                                )) {
                                    Text("30 FPS").tag(30)
                                    Text("60 FPS").tag(60)
                                }
                                .pickerStyle(.segmented)
                                .controlSize(.small)
                                .frame(width: 140)
                            }

                            CapsuleSlider(
                                title: "Sync Brightness Boost",
                                icon: "sun.max.fill",
                                value: Binding(
                                    get: { state.syncParams.resolvedBrightnessBoost },
                                    set: { var p = state.syncParams; p.brightnessBoost = $0; state.updateSyncParams(p) }
                                ),
                                range: 1.0...2.5,
                                tint: .yellow,
                                compact: true,
                                valueFormatter: { String(format: "%.2fx", $0) }
                            )

                            CapsuleSlider(
                                title: "Smoothness",
                                icon: "waveform.path",
                                value: Binding(
                                    get: { state.syncParams.smoothing },
                                    set: { var p = state.syncParams; p.smoothing = $0; state.updateSyncParams(p) }
                                ),
                                range: 0.0...0.88,
                                compact: true
                            )

                            CapsuleSlider(
                                title: "Edge Blur",
                                icon: "aqi.medium",
                                value: Binding(
                                    get: { state.syncParams.resolvedEdgeBlur },
                                    set: { var p = state.syncParams; p.edgeBlur = $0; state.updateSyncParams(p) }
                                ),
                                range: 0.0...1.0,
                                tint: .cyan,
                                compact: true
                            )

                            CapsuleSlider(
                                title: "Color Vibrance",
                                icon: "drop.fill",
                                value: Binding(
                                    get: { state.syncParams.saturationBoost },
                                    set: { var p = state.syncParams; p.saturationBoost = $0; state.updateSyncParams(p) }
                                ),
                                range: 0.8...1.9,
                                tint: .purple,
                                compact: true,
                                valueFormatter: { String(format: "%.2fx", $0) }
                            )

                            CapsuleSlider(
                                title: "Dark Ambient Floor",
                                icon: "moon.fill",
                                value: Binding(
                                    get: { state.syncParams.ambientFloor },
                                    set: { var p = state.syncParams; p.ambientFloor = $0; state.updateSyncParams(p) }
                                ),
                                range: 0.0...0.18,
                                tint: .orange,
                                compact: true
                            )

                            HStack {
                                Spacer()
                                Button {
                                    var defaults = SyncParameters()
                                    defaults.mode = state.syncParams.mode
                                    state.updateSyncParams(defaults)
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
