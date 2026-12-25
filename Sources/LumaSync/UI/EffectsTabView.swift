import SwiftUI

public struct EffectsTabView: View {
    @ObservedObject var state: AppState

    private let columns = [
        GridItem(.flexible(), spacing: 7),
        GridItem(.flexible(), spacing: 7)
    ]

    private var isEffectsActive: Bool {
        state.isPowerOn && state.mode == .effects
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Calibrated Scenes", trailing: isEffectsActive ? "30 FPS" : nil)

            GlassCard(padding: 11) {
                VStack(alignment: .leading, spacing: 10) {
                    ModeHeaderRow(
                        title: isEffectsActive ? "Playing \(state.selectedEffect.rawValue)" : "Animated ambient scenes",
                        subtitle: "30 FPS · Calibrated to your wall",
                        isOn: Binding(
                            get: { isEffectsActive },
                            set: { newVal in
                                if newVal != isEffectsActive {
                                    state.toggleEffects()
                                }
                            }
                        )
                    )

                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(AmbientEffect.allCases) { effect in
                            let isSelected = isEffectsActive && state.selectedEffect == effect
                            Button {
                                state.selectEffect(effect)
                            } label: {
                                HStack(spacing: 7) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: effect.previewColors,
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 21, height: 21)
                                        Image(systemName: effect.icon)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                            .shadow(color: .black.opacity(0.35), radius: 1)
                                    }

                                    Text(effect.rawValue)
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

                    CapsuleSlider(
                        title: "Animation Speed",
                        icon: "gauge.with.dots.needle.67percent",
                        value: Binding(
                            get: { state.effectSpeed },
                            set: { state.setEffectSpeed($0) }
                        ),
                        range: 0.05...1.0,
                        tint: .cyan,
                        compact: true
                    )

                    HStack {
                        Spacer()
                        Button {
                            state.setEffectSpeed(0.45)
                        } label: {
                            Label("Reset Speed", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }
        }
    }
}
