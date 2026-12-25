import SwiftUI
import AppKit

/// Vorssaint-inspired floating menu bar popover:
///   • Top caret arrow pointing directly to the menu bar logo
///   • Centered floating custom logo + subtle status pill & pin button
///   • Compact Monitor Preview + Master Power & Global Brightness bar
///   • Clean 4-mode icon bar (Color, Sync, Audio, Effects) with active running indicator dots
///   • Focused zero-scroll tab content
///   • Clean Vorssaint bottom footer bar (Settings | Quit)
public struct PanelView: View {
    @ObservedObject var state: AppState
    public var onHeightChange: ((CGFloat) -> Void)? = nil
    @State private var isEditingScene = false
    @State private var editingSceneTarget: SavedScene? = nil
    @State private var sceneNameInput = ""
    @State private var sceneIconInput = "sparkles"
    @State private var sceneUpdateLights = false

    private let sceneIcons: [String] = [
        "sun.max.fill", "moon.fill", "film.fill", "waveform",
        "gamecontroller.fill", "sparkles", "flame.fill", "bolt.fill",
        "headphones", "desktopcomputer", "book.fill", "cup.and.saucer.fill",
        "heart.fill", "star.fill", "leaf.fill", "paintpalette.fill"
    ]

    private var connectionStatusInfo: (text: String, color: Color) {
        switch state.connectionState {
        case .connected(let info):
            return ("\(info.lampsAmount) LEDs", .green)
        case .connecting:
            return ("Connecting", .yellow)
        case .blockedByLegacySyncLight:
            return ("SyncLight Busy", .orange)
        case .disconnected:
            return ("Offline", .red)
        case .error:
            return ("USB Error", .red)
        }
    }

    private var monitorStatusLabel: String {
        if !state.isPowerOn { return "Lights Off" }
        switch state.mode {
        case .color:
            return state.isWhiteMode
                ? (state.solidColor.hexString == "#FFFFFF" ? "White" : "\(Int(round(state.kelvin)))K White")
                : state.solidColor.hexString
        case .sync:
            return state.isSyncRunning ? "Sync · \(Int(round(state.liveSyncFPS))) FPS" : "Screen Sync"
        case .audio:
            return state.isAudioRunning ? state.audioParams.style.rawValue : "Music Visualizer"
        case .effects:
            return state.selectedEffect.rawValue
        }
    }

    public var body: some View {
        let bubbleShape = PopoverBubbleShape(
            cornerRadius: 16,
            arrowWidth: 24,
            arrowHeight: 10,
            arrowOffset: state.popoverArrowOffset
        )

        ZStack {
            LiquidGlassBackdrop(useLiquidGlass: state.useLiquidGlass)

            VStack(spacing: 10) {
                // 1. Centered Vorssaint-style Logo Header
                topLogoBar

                // Optional Banners (only shown when relevant)
                if case .blockedByLegacySyncLight = state.connectionState {
                    conflictBanner
                } else if case .error(let msg) = state.connectionState {
                    errorBanner(msg)
                }

                if !state.hasSeenBackgroundPrompt && !state.launchAtLogin {
                    backgroundPromptBanner
                }

                // 2. Always-Visible Monitor Preview + Master Power & Global Brightness
                masterControlCard

                // 2.5. 1-Click Saved Scenes Quick Chips (Vorssaint pill strip)
                quickScenesRow

                // 3. Clean 4-Mode Icon Bar (sits right above the mode card it controls)
                iconTabBar

                // 4. Focused Active Tab Content (auto-expands popover height — zero ScrollView!)
                Group {
                    switch state.selectedTab {
                    case .color:
                        ColorTabView(state: state)
                    case .sync:
                        SyncTabView(state: state)
                    case .audio:
                        AudioTabView(state: state)
                    case .effects:
                        EffectsTabView(state: state)
                    }
                }
                .transaction { $0.animation = nil }

                // 5. Vorssaint Bottom Footer Bar (Settings | Quit)
                footerBar
            }
            .padding(.top, 20) // Accounts for 10pt top caret arrow + 10pt inner padding
            .padding(.horizontal, 14)
            .padding(.bottom, 13)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { onHeightChange?(geo.size.height) }
                        .onChange(of: geo.size.height) { _, newH in
                            onHeightChange?(newH)
                        }
                }
            )
        }
        .frame(width: 344)
        .fixedSize(horizontal: false, vertical: true)
        .clipShape(bubbleShape)
        .overlay(
            bubbleShape
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
        )
    }

    // MARK: - Top Centered Logo Bar

    private var topLogoBar: some View {
        ZStack {
            // Centered floating custom LumaSync logo
            LumaSyncLogoBadge(size: 26)

            // Left: subtle hardware status pill | Right: Pin toggle
            HStack {
                HStack(spacing: 5) {
                    Circle()
                        .fill(connectionStatusInfo.color)
                        .frame(width: 6, height: 6)
                    Text(connectionStatusInfo.text)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.06)))

                Spacer()

                Button {
                    state.isPinned.toggle()
                } label: {
                    Image(systemName: state.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(state.isPinned ? Color.accentColor : .secondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(state.isPinned ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .vorssaintHover(cornerRadius: 12)
                .help(state.isPinned ? "Unpin popover" : "Keep popover open")
            }
        }
        .frame(height: 28)
    }

    // MARK: - 1-Click Saved Scenes Quick Chips (Wrapping Grid — Zero Clipping!)

    private let sceneColumns = [
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5)
    ]

    private var quickScenesRow: some View {
        VStack(spacing: 6) {
            LazyVGrid(columns: sceneColumns, spacing: 5) {
                ForEach(state.savedScenes) { scene in
                    let isActive = state.isPowerOn && state.activeSceneID == scene.id
                    Button {
                        state.applyScene(scene)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: scene.icon)
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(scene.name)
                                .font(.system(size: 10, weight: isActive ? .semibold : .medium))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5.5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isActive ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.06))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(isActive ? Color.accentColor.opacity(0.75) : Color.primary.opacity(0.08), lineWidth: 0.8)
                        )
                        .foregroundStyle(isActive ? Color.accentColor : .primary.opacity(0.88))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .vorssaintHover(cornerRadius: 12)
                    .help("Apply \(scene.name) · Right-click to edit, update, or delete")
                    .contextMenu {
                        Button("Edit Name & Icon…") {
                            editingSceneTarget = scene
                            sceneNameInput = scene.name
                            sceneIconInput = scene.icon
                            sceneUpdateLights = false
                            isEditingScene = true
                        }
                        Button("Update with Current Lights") {
                            state.overwriteScene(scene)
                        }
                        Divider()
                        Button("Delete Scene", role: .destructive) {
                            if editingSceneTarget?.id == scene.id {
                                isEditingScene = false
                                editingSceneTarget = nil
                            }
                            state.removeScene(scene)
                        }
                    }
                }

                // Always-visible '+ Save' chip right inside the grid!
                Button {
                    if isEditingScene && editingSceneTarget == nil {
                        isEditingScene = false
                    } else {
                        editingSceneTarget = nil
                        sceneNameInput = ""
                        sceneIconInput = defaultIconForCurrentMode()
                        sceneUpdateLights = true
                        isEditingScene = true
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: (isEditingScene && editingSceneTarget == nil) ? "xmark" : "plus")
                            .font(.system(size: 9.5, weight: .bold))
                        Text((isEditingScene && editingSceneTarget == nil) ? "Cancel" : "Save")
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5.5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.primary.opacity(0.045))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
                    )
                    .foregroundStyle(.secondary)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .vorssaintHover(cornerRadius: 12)
                .help("Save current setup as a 1-click scene")
            }

            if isEditingScene {
                sceneEditorCard
            }
        }
    }

    private func defaultIconForCurrentMode() -> String {
        switch state.mode {
        case .color:   return state.isWhiteMode ? "sun.max.fill" : "paintpalette.fill"
        case .sync:    return "film.fill"
        case .audio:   return "waveform"
        case .effects: return "sparkles"
        }
    }

    private var sceneEditorCard: some View {
        let isEdit = editingSceneTarget != nil
        let iconColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 8)

        return GlassCard(padding: 9) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(isEdit ? "Edit Scene" : "New Saved Scene")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        isEditingScene = false
                        editingSceneTarget = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Image(systemName: sceneIconInput)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.16)))

                    TextField("Scene name (e.g. Gaming)", text: $sceneNameInput, onCommit: commitSceneEditor)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.08)))

                    Button(isEdit ? "Update" : "Save", action: commitSceneEditor)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(sceneNameInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                // Icon Picker Grid (16 curated icons, 2 rows of 8)
                LazyVGrid(columns: iconColumns, spacing: 5) {
                    ForEach(sceneIcons, id: \.self) { sym in
                        let picked = sceneIconInput == sym
                        Button {
                            sceneIconInput = sym
                        } label: {
                            Image(systemName: sym)
                                .font(.system(size: 11, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(picked ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(picked ? Color.accentColor : Color.clear, lineWidth: 1)
                                )
                                .foregroundStyle(picked ? Color.accentColor : .secondary)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .vorssaintHover(cornerRadius: 6)
                    }
                }

                if isEdit {
                    Toggle("Also update scene with current light settings", isOn: $sceneUpdateLights)
                        .font(.system(size: 10.5))
                        .toggleStyle(.checkbox)
                        .controlSize(.small)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func commitSceneEditor() {
        let trimmed = sceneNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let target = editingSceneTarget {
            state.editScene(target, name: trimmed, icon: sceneIconInput, updateLights: sceneUpdateLights)
        } else {
            state.saveCurrentAsScene(name: trimmed, icon: sceneIconInput)
        }
        isEditingScene = false
        editingSceneTarget = nil
        sceneNameInput = ""
    }

    // MARK: - Vorssaint 4-Mode Icon Bar (Pure icons only — clean blue translucent active pill)

    private var iconTabBar: some View {
        HStack(spacing: 5) {
            ForEach(PanelTab.allCases) { tab in
                let isSelected = state.selectedTab == tab
                let isActiveMode = state.isPowerOn && state.mode == tab.correspondingMode

                Button {
                    state.selectedTab = tab
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 14.5, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? Color.accentColor.opacity(0.26) : Color.clear)
                            )
                            .foregroundStyle(isSelected ? Color.accentColor : .secondary)

                        if isActiveMode && !isSelected {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 5.5, height: 5.5)
                                .offset(x: -7, y: 5)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .vorssaintHover(cornerRadius: 8)
                .help(tab.rawValue)
            }
        }
        .padding(3.5)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.75)
        )
    }

    // MARK: - Compact Monitor Preview + Global Power & Brightness Card

    private var masterControlCard: some View {
        GlassCard(padding: 9) {
            VStack(spacing: 8) {
                MonitorVisualizerView(
                    leds: state.previewLEDs,
                    layout: state.layout,
                    isPowerOn: state.isPowerOn,
                    statusLabel: monitorStatusLabel
                )

                HStack(spacing: 8) {
                    // Compact Power Pill
                    Button {
                        state.togglePower()
                    } label: {
                        Image(systemName: "power")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 28, height: 22)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(state.isPowerOn ? Color.green.opacity(0.85) : Color.primary.opacity(0.10))
                            )
                            .foregroundStyle(state.isPowerOn ? .white : .secondary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(state.isPowerOn ? "Turn Lights Off" : "Turn Lights On")

                    // Single Global Brightness Capsule Slider
                    CapsuleSlider(
                        title: "",
                        icon: "sun.max.fill",
                        value: Binding(
                            get: { state.brightness },
                            set: { state.setBrightness($0) }
                        ),
                        range: 0.04...1.0,
                        tint: state.isPowerOn ? (state.mode == .color ? state.solidColor.swiftUIColor : .accentColor) : .gray,
                        compact: true
                    )

                    Text("\(Int(round(state.brightness * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, alignment: .trailing)
                }
            }
        }
    }

    // MARK: - Vorssaint Bottom Footer Bar (Settings | Quit)

    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                state.openSettingsWindow()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("Settings")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.11), lineWidth: 0.75)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .vorssaintHover(cornerRadius: 8.5)

            Button {
                NSApp.terminate(nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "power")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("Quit")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.11), lineWidth: 0.75)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .vorssaintHover(cornerRadius: 8.5)
        }
        .foregroundStyle(.primary.opacity(0.85))
    }

    // MARK: - Contextual Banners

    private var backgroundPromptBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "bolt.shield.fill")
                .foregroundStyle(Color.accentColor)
                .font(.system(size: 13))
            VStack(alignment: .leading, spacing: 1) {
                Text("Run always in background?")
                    .font(.system(size: 10.5, weight: .semibold))
                Text("Open at login in your menu bar.")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button("Later") { state.dismissBackgroundPrompt() }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            Button("Enable") { state.enableBackgroundAlwaysOn() }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor.opacity(0.32), lineWidth: 0.75))
    }

    private var conflictBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "cable.connector.slash")
                .foregroundStyle(.orange)
                .font(.system(size: 12.5))
            VStack(alignment: .leading, spacing: 1) {
                Text("Old SyncLight.app holds USB")
                    .font(.system(size: 10.5, weight: .semibold))
                Text("Switch control to LumaSync.")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Take Over") { state.takeOverFromLegacySyncLight() }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .controlSize(.mini)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange.opacity(0.35), lineWidth: 0.75))
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
            Button("Retry") { state.reconnectDevice() }
                .buttonStyle(.bordered)
                .controlSize(.mini)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.red.opacity(0.12)))
    }
}
