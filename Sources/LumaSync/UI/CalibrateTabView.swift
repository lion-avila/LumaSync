import SwiftUI

public struct CalibrateTabView: View {
    @ObservedObject var state: AppState

    private let presets: [(title: String, subtitle: String, profile: ColorCalibrationProfile)] = [
        ("Balanced Fix", "Neutral white", .balancedLED),
        ("Warm Studio", "Less blue", .warmStudio),
        ("Crisp Day", "6500K feel", .crispDaylight),
        ("Raw LED", "Uncalibrated", .rawUncalibrated)
    ]

    public var body: some View {
        let previewOut = state.calibration.calibratedBytesPreview(for: .white, brightness: state.brightness)

        VStack(spacing: 10) {
            // Interactive Live White Balance Test Banner
            GlassCard(padding: 11) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("True White Calibration")
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("Tames overpowering blue LEDs so colors on screen match your eyes.")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Button {
                            state.toggleCalibrationWhiteTest()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: state.isCalibrationWhiteTestActive ? "checkmark.circle.fill" : "lightbulb.max.fill")
                                    .font(.system(size: 10.5))
                                Text(state.isCalibrationWhiteTestActive ? "Testing" : "Test White")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(state.isCalibrationWhiteTestActive ? Color.green.opacity(0.85) : Color.primary.opacity(0.14))
                            )
                            .foregroundStyle(state.isCalibrationWhiteTestActive ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }

                    // Quick calibration presets
                    HStack(spacing: 5) {
                        ForEach(presets, id: \.title) { preset in
                            let isMatch = abs(state.calibration.redGain - preset.profile.redGain) < 0.02
                                && abs(state.calibration.greenGain - preset.profile.greenGain) < 0.02
                                && abs(state.calibration.blueGain - preset.profile.blueGain) < 0.02
                                && abs(state.calibration.gamma - preset.profile.gamma) < 0.05
                            Button {
                                var p = preset.profile
                                p.wireOrder = state.calibration.wireOrder
                                p.usbPowerLimit = state.calibration.usbPowerLimit
                                state.updateCalibration(p)
                            } label: {
                                VStack(spacing: 1) {
                                    Text(preset.title)
                                        .font(.system(size: 10, weight: .semibold))
                                    Text(preset.subtitle)
                                        .font(.system(size: 8.5))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(isMatch ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.04))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(isMatch ? Color.accentColor.opacity(0.75) : Color.clear, lineWidth: 1)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Per-Channel Gain & Gamma Controls
            GlassCard(padding: 11) {
                VStack(spacing: 9) {
                    SectionLabel(
                        text: "Channel White Point",
                        trailing: "OUT R:\(previewOut.r) G:\(previewOut.g) B:\(previewOut.b)"
                    )

                    CapsuleSlider(
                        title: "Red Gain",
                        icon: "circle.fill",
                        value: Binding(
                            get: { state.calibration.redGain },
                            set: {
                                var c = state.calibration
                                c.redGain = $0
                                state.updateCalibration(c)
                            }
                        ),
                        range: 0.15...1.0,
                        tint: Color(red: 1.0, green: 0.28, blue: 0.28)
                    )

                    CapsuleSlider(
                        title: "Green Gain",
                        icon: "circle.fill",
                        value: Binding(
                            get: { state.calibration.greenGain },
                            set: {
                                var c = state.calibration
                                c.greenGain = $0
                                state.updateCalibration(c)
                            }
                        ),
                        range: 0.15...1.0,
                        tint: Color(red: 0.22, green: 0.85, blue: 0.42)
                    )

                    CapsuleSlider(
                        title: "Blue Gain (Lower = Warmer White)",
                        icon: "circle.fill",
                        value: Binding(
                            get: { state.calibration.blueGain },
                            set: {
                                var c = state.calibration
                                c.blueGain = $0
                                state.updateCalibration(c)
                            }
                        ),
                        range: 0.10...1.0,
                        tint: Color(red: 0.24, green: 0.56, blue: 1.0)
                    )

                    CapsuleSlider(
                        title: "Perceptual Gamma",
                        icon: "chart.line.uptrend.xyaxis",
                        value: Binding(
                            get: { state.calibration.gamma },
                            set: {
                                var c = state.calibration
                                c.gamma = $0
                                state.updateCalibration(c)
                            }
                        ),
                        range: 1.0...2.6,
                        tint: .purple,
                        valueFormatter: { String(format: "%.2f", $0) }
                    )

                    HStack {
                        Spacer()
                        Button {
                            state.updateCalibration(.balancedLED)
                        } label: {
                            Label("Reset to Defaults", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    .padding(.top, 2)
                }
            }

            // Hardware Wire Order & USB Power Cap
            GlassCard(padding: 11) {
                VStack(spacing: 8) {
                    HStack {
                        Label("LED Wire Order", systemImage: "cable.connector")
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.calibration.wireOrder },
                            set: {
                                var c = state.calibration
                                c.wireOrder = $0
                                state.updateCalibration(c)
                            }
                        )) {
                            ForEach(WireOrder.allCases) { order in
                                Text(order.rawValue).tag(order)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 82)
                    }

                    Divider().opacity(0.3)

                    Toggle(isOn: Binding(
                        get: { state.calibration.usbPowerLimit },
                        set: {
                            var c = state.calibration
                            c.usbPowerLimit = $0
                            state.updateCalibration(c)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("USB Safe Power Limiter")
                                .font(.system(size: 11.5, weight: .medium))
                            Text("Preserves white balance while capping total USB draw")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                }
            }
        }
        .onDisappear {
            if state.isCalibrationWhiteTestActive {
                state.isCalibrationWhiteTestActive = false
                state.applyCurrentOutput()
            }
        }
    }
}
