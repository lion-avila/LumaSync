import SwiftUI
import AppKit

public enum SettingsSection: String, CaseIterable, Identifiable {
    case general     = "General"
    case display     = "Strip & Sync"
    case calibration = "Calibration"
    case automation  = "Automation"
    case shortcuts   = "Keyboard Shortcuts"
    case about       = "About"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .general:     return "gearshape.fill"
        case .display:     return "display"
        case .calibration: return "slider.horizontal.3"
        case .automation:  return "clock.badge.checkmark"
        case .shortcuts:   return "command"
        case .about:       return "info.circle.fill"
        }
    }

    public var group: String {
        switch self {
        case .general, .display, .calibration: return "Essentials"
        case .automation, .shortcuts:          return "Intelligence"
        case .about:                           return "App"
        }
    }
}

/// Vorssaint-inspired native macOS Settings window.
public struct SettingsWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var state: AppState
    @State private var selectedSection: SettingsSection = .general
    @State private var searchText: String = ""
    @State private var recordingAction: HotKeyAction? = nil
    @State private var keyMonitor: Any? = nil
    @State private var copiedURL: String? = nil

    private func items(in group: String) -> [SettingsSection] {
        SettingsSection.allCases.filter {
            $0.group == group && (searchText.isEmpty || $0.rawValue.localizedCaseInsensitiveContains(searchText))
        }
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left Sidebar (Full-height frosted Vorssaint Settings sidebar extending under traffic lights)
            ZStack {
                if state.useLiquidGlass {
                    VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
                    (colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.30))
                } else {
                    (colorScheme == .dark ? Color(red: 0.145, green: 0.15, blue: 0.165) : Color(white: 0.94))
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        TextField("Search settings", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.08)))
                    .padding(.horizontal, 12)
                    .padding(.top, 42) // Breathing room below traffic lights

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(["Essentials", "Intelligence", "App"], id: \.self) { grp in
                                let grpItems = items(in: grp)
                                if !grpItems.isEmpty {
                                    sidebarGroup(title: grp, items: grpItems)
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                    }

                    Spacer()
                }
            }
            .frame(width: 214)

            Divider().opacity(0.5)

            // Right Detail Pane (Vorssaint deep charcoal / crisp light surface)
            ZStack {
                (colorScheme == .dark
                    ? Color(red: 0.115, green: 0.12, blue: 0.13)
                    : Color(white: 0.97))

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(selectedSection.rawValue)
                            .font(.system(size: 20, weight: .bold))
                            .padding(.top, 16)
                            .padding(.bottom, 2)

                        switch selectedSection {
                        case .general:     generalPane
                        case .display:     displayPane
                        case .calibration: calibrationPane
                        case .automation:  automationPane
                        case .shortcuts:   shortcutsPane
                        case .about:       aboutPane
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.all, edges: .top)
        .frame(width: 740, height: 560)
        .onDisappear { stopRecordingKey() }
    }

    private func sidebarGroup(title: String, items: [SettingsSection]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.bottom, 2)

            ForEach(items) { item in
                let isSelected = selectedSection == item
                Button {
                    stopRecordingKey()
                    selectedSection = item
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: item.icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(isSelected ? .white : Color.accentColor)
                            .frame(width: 18)
                        Text(item.rawValue)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : .primary)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(isSelected ? Color.accentColor : Color.clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - General Pane

    private var generalPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsCard {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        iconBadge("laptopcomputer")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch at login")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Opens by itself in the menu bar every time you turn on your Mac.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.launchAtLogin },
                            set: { state.setLaunchAtLogin($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    HStack(spacing: 12) {
                        iconBadge("sparkles.rectangle.stack")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Default mode on launch")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Choose which lighting mode starts automatically when LumaSync opens.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.defaultStartupMode },
                            set: {
                                state.defaultStartupMode = $0
                                state.scheduleSave()
                            }
                        )) {
                            ForEach(DefaultStartupMode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }

                    Divider().opacity(0.35)

                    HStack(spacing: 12) {
                        iconBadge("moon.zzz.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Auto-off on sleep & restore on wake")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Turns off the LED strip when your display sleeps and restores it automatically.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.autoOffOnSleep },
                            set: {
                                state.autoOffOnSleep = $0
                                state.autoRestoreOnWake = $0
                                state.scheduleSave()
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    HStack(spacing: 12) {
                        iconBadge("aqi.medium")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Smooth fade transitions")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Gently fades the monitor backlight when turning power on or off.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.smoothTransitions },
                            set: {
                                state.smoothTransitions = $0
                                state.scheduleSave()
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }
                }
            }

            settingsCard {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Appearance")
                        .font(.system(size: 13.5, weight: .semibold))

                    HStack(spacing: 14) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            appearancePreviewCard(mode)
                        }
                    }

                    Text("Applies to LumaSync's own windows and panels, not to the whole Mac.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    Divider().opacity(0.35)

                    HStack(spacing: 12) {
                        iconBadge("sparkles")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Liquid Glass")
                                .font(.system(size: 13, weight: .semibold))
                            Text("See-through, glass-like menu bar panel.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.useLiquidGlass },
                            set: {
                                state.useLiquidGlass = $0
                                state.scheduleSave()
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }
                }
            }
        }
    }

    // MARK: - Automation Pane (Circadian + App-Aware Auto Profiles)

    private var automationPane: some View {
        let circEval = state.circadianConfig.evaluate()
        return VStack(alignment: .leading, spacing: 14) {
            // 1. Circadian Day -> Night Auto-Warmth
            settingsCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        iconBadge("sun.horizon.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Circadian Day → Night Auto-Warmth")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Night Shift for your wall · Currently \(Int(circEval.kelvin))K (\(circEval.phaseName))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.circadianConfig.enabled },
                            set: {
                                var c = state.circadianConfig
                                c.enabled = $0
                                state.updateCircadianConfig(c)
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Daytime White: \(Int(state.circadianConfig.dayKelvin))K")
                                .font(.system(size: 11.5, weight: .medium))
                            Slider(value: Binding(
                                get: { state.circadianConfig.dayKelvin },
                                set: { var c = state.circadianConfig; c.dayKelvin = $0; state.updateCircadianConfig(c) }
                            ), in: 4000...6500, step: 100)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Nighttime Amber: \(Int(state.circadianConfig.nightKelvin))K")
                                .font(.system(size: 11.5, weight: .medium))
                            Slider(value: Binding(
                                get: { state.circadianConfig.nightKelvin },
                                set: { var c = state.circadianConfig; c.nightKelvin = $0; state.updateCircadianConfig(c) }
                            ), in: 1900...3800, step: 100)
                        }
                    }

                    HStack(spacing: 16) {
                        HStack {
                            Text("Sunrise")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            Stepper(
                                value: Binding(
                                    get: { Int(state.circadianConfig.sunriseHour) },
                                    set: { var c = state.circadianConfig; c.sunriseHour = Double($0); state.updateCircadianConfig(c) }
                                ),
                                in: 4...11
                            ) {
                                Text(String(format: "%02d:00", Int(state.circadianConfig.sunriseHour)))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            }
                            .controlSize(.small)
                        }

                        Spacer()

                        HStack {
                            Text("Sunset Shift")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            Stepper(
                                value: Binding(
                                    get: { Int(state.circadianConfig.sunsetHour) },
                                    set: { var c = state.circadianConfig; c.sunsetHour = Double($0); state.updateCircadianConfig(c) }
                                ),
                                in: 15...23
                            ) {
                                Text(String(format: "%02d:00", Int(state.circadianConfig.sunsetHour)))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            }
                            .controlSize(.small)
                        }
                    }

                    Toggle("Also dim brightness to \(Int(round(state.circadianConfig.nightBrightness * 100)))% at night", isOn: Binding(
                        get: { state.circadianConfig.dimAtNight },
                        set: { var c = state.circadianConfig; c.dimAtNight = $0; state.updateCircadianConfig(c) }
                    ))
                    .font(.system(size: 12))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }

            // 2. App-Aware Auto Profiles
            settingsCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        iconBadge("app.badge.checkmark")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("App-Aware Auto Profiles")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Automatically switch lighting modes when matching apps become active.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.appProfilesConfig.enabled },
                            set: {
                                var cfg = state.appProfilesConfig
                                cfg.enabled = $0
                                state.updateAppProfilesConfig(cfg)
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    ForEach(state.appProfilesConfig.rules) { rule in
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { rule.isEnabled },
                                set: { enabled in
                                    var cfg = state.appProfilesConfig
                                    if let idx = cfg.rules.firstIndex(where: { $0.id == rule.id }) {
                                        cfg.rules[idx].isEnabled = enabled
                                        state.updateAppProfilesConfig(cfg)
                                    }
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)

                            Text(rule.appName)
                                .font(.system(size: 12, weight: .medium))
                                .frame(width: 115, alignment: .leading)
                                .lineLimit(1)

                            Spacer()

                            Picker("", selection: Binding(
                                get: { rule.action },
                                set: { act in
                                    var cfg = state.appProfilesConfig
                                    if let idx = cfg.rules.firstIndex(where: { $0.id == rule.id }) {
                                        cfg.rules[idx].action = act
                                        state.updateAppProfilesConfig(cfg)
                                    }
                                }
                            )) {
                                ForEach(AppProfileAction.allCases) { act in
                                    Text(act.rawValue).tag(act)
                                }
                            }
                            .labelsHidden()
                            .controlSize(.small)
                            .frame(width: 175)

                            Button {
                                var cfg = state.appProfilesConfig
                                cfg.rules.removeAll { $0.id == rule.id }
                                state.updateAppProfilesConfig(cfg)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        Menu("+ Add Running App") {
                            let running = NSWorkspace.shared.runningApplications.filter {
                                $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != "com.lumasync.app"
                            }
                            ForEach(running, id: \.processIdentifier) { app in
                                if let bid = app.bundleIdentifier, let name = app.localizedName {
                                    Button(name) {
                                        var cfg = state.appProfilesConfig
                                        if !cfg.rules.contains(where: { $0.bundleIdentifier == bid }) {
                                            cfg.rules.append(AppProfileRule(appName: name, bundleIdentifier: bid, action: .syncAutoCrop))
                                            state.updateAppProfilesConfig(cfg)
                                        }
                                    }
                                }
                            }
                        }
                        .controlSize(.small)
                        Spacer()
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Keyboard Shortcuts & URL Scheme Pane (Vorssaint Global Shortcut Style!)

    private var shortcutsPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        iconBadge("keyboard.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable global keyboard shortcuts")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Works in any app or full-screen game, no extra permissions.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { state.hotKeyConfig.enabled },
                            set: {
                                var cfg = state.hotKeyConfig
                                cfg.enabled = $0
                                state.updateHotKeyConfig(cfg)
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    ForEach(HotKeyAction.allCases) { action in
                        let binding = state.hotKeyConfig.binding(for: action)
                        let isRec = recordingAction == action

                        HStack(spacing: 8) {
                            Text(action.rawValue)
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer()

                            Button {
                                if isRec {
                                    stopRecordingKey()
                                } else {
                                    startRecordingKey(for: action)
                                }
                            } label: {
                                Text(isRec ? "Press keys…" : (binding?.displayString ?? "None"))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .frame(minWidth: 88)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isRec ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.09))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(isRec ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)

                            Button {
                                var cfg = state.hotKeyConfig
                                cfg.bindings.removeValue(forKey: action.rawValue)
                                state.updateHotKeyConfig(cfg)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Clear shortcut")

                            Button("Reset") {
                                var cfg = state.hotKeyConfig
                                cfg.bindings[action.rawValue] = action.defaultBinding
                                state.updateHotKeyConfig(cfg)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }

            // Apple Shortcuts / Focus Modes / Raycast URL Scheme Card
            settingsCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        iconBadge("link")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Apple Shortcuts, Focus Modes & Raycast")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Trigger LumaSync from any Focus Mode, Shortcut, or terminal using lumasync:// URLs.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Divider().opacity(0.35)

                    let urls: [(label: String, uri: String)] = [
                        ("Toggle Power", "lumasync://toggle"),
                        ("Turn Off (Sleep Focus)", "lumasync://off"),
                        ("Screen Sync (Gaming Focus)", "lumasync://mode/sync"),
                        ("Music Visualizer", "lumasync://mode/audio"),
                        ("Warm 2700K", "lumasync://kelvin/2700"),
                        ("Apply Saved Scene", "lumasync://scene/Work%20White")
                    ]

                    ForEach(urls, id: \.uri) { item in
                        HStack {
                            Text(item.label)
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            Text(item.uri)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Button(copiedURL == item.uri ? "Copied" : "Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(item.uri, forType: .string)
                                copiedURL = item.uri
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                    if copiedURL == item.uri { copiedURL = nil }
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }
            }
        }
    }

    private func startRecordingKey(for action: HotKeyAction) {
        stopRecordingKey()
        recordingAction = action
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = HotKeyBinding.carbonModifiers(from: event.modifierFlags)
            if event.keyCode == 53 { // Escape cancels
                stopRecordingKey()
                return nil
            }
            guard mods != 0 else { return nil } // Require at least one modifier key
            var cfg = state.hotKeyConfig
            cfg.bindings[action.rawValue] = HotKeyBinding(keyCode: UInt32(event.keyCode), modifiers: mods)
            state.updateHotKeyConfig(cfg)
            stopRecordingKey()
            return nil
        }
    }

    private func stopRecordingKey() {
        recordingAction = nil
        if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
    }

    // MARK: - Strip & Sync Pane

    private var displayPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsCard {
                VStack(spacing: 12) {
                    HStack {
                        Text("LED Count")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Stepper(
                            value: Binding(
                                get: { state.layout.ledCount },
                                set: { var l = state.layout; l.ledCount = $0; state.updateLayout(l) }
                            ),
                            in: 12...254
                        ) {
                            Text("\(state.layout.ledCount) LEDs")
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        }
                    }

                    Divider().opacity(0.35)

                    HStack {
                        Text("Edges Covered")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.layout.edgeCount },
                            set: { var l = state.layout; l.edgeCount = $0; state.updateLayout(l) }
                        )) {
                            Text("3 Edges").tag(3)
                            Text("4 Edges").tag(4)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 170)
                    }

                    Divider().opacity(0.35)

                    HStack {
                        Text("Strip Direction")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.layout.direction },
                            set: { var l = state.layout; l.direction = $0; state.updateLayout(l) }
                        )) {
                            ForEach(StripDirection.allCases) { dir in
                                Text(dir.rawValue).tag(dir)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }
                }
            }

            settingsCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Connected Hardware")
                        .font(.system(size: 13, weight: .semibold))
                    if let info = state.deviceInfo {
                        detailRow("Controller", "Robobloq USBHID (1A86:FE07)")
                        detailRow("Model & Firmware", "\(info.modelID) · v\(info.firmwareVersion)")
                        detailRow("UUID", info.uuid)
                    } else {
                        detailRow("Controller", "Waiting for Robobloq USBHID (1A86:FE07)")
                    }
                    HStack {
                        Spacer()
                        Button("Reconnect USB") { state.reconnectDevice() }
                            .buttonStyle(.bordered)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - Calibration Pane

    private var calibrationPane: some View {
        CalibrateTabView(state: state)
    }

    // MARK: - About Pane

    private var aboutPane: some View {
        settingsCard {
            VStack(spacing: 14) {
                LumaSyncLogoBadge(size: 56)
                VStack(spacing: 4) {
                    Text("LumaSync")
                        .font(.system(size: 18, weight: .bold))
                    Text("Version 1.2.0 · Native macOS Apple Silicon")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Text("A lightweight, menu-bar-first controller for Robobloq USB monitor backlights with gray-wall white-balance calibration, 60 FPS ScreenCaptureKit sync, CoreAudio music visualization, and full macOS automation.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)

                Button("Reset Launch-at-Login Prompt") {
                    state.hasSeenBackgroundPrompt = false
                    state.scheduleSave()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Helpers

    private func appearancePreviewCard(_ mode: AppAppearanceMode) -> some View {
        let isSelected = state.appearanceMode == mode
        return Button {
            state.setAppearanceMode(mode)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    switch mode {
                    case .system:
                        GeometryReader { geo in
                            ZStack {
                                miniWindowPreview(isDark: false)
                                miniWindowPreview(isDark: true)
                                    .mask(
                                        Path { p in
                                            p.move(to: CGPoint(x: geo.size.width, y: 0))
                                            p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                                            p.addLine(to: CGPoint(x: 0, y: geo.size.height))
                                            p.closeSubpath()
                                        }
                                    )
                            }
                        }
                    case .light:
                        miniWindowPreview(isDark: false)
                    case .dark:
                        miniWindowPreview(isDark: true)
                    }
                }
                .frame(height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: isSelected ? 2.2 : 0.8)
                )

                Text(mode.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func miniWindowPreview(isDark: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            (isDark ? Color(white: 0.13) : Color(white: 0.94))
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 3) {
                    Circle().fill(Color.red.opacity(0.85)).frame(width: 5, height: 5)
                    Circle().fill(Color.yellow.opacity(0.85)).frame(width: 5, height: 5)
                    Circle().fill(Color.green.opacity(0.85)).frame(width: 5, height: 5)
                }
                RoundedRectangle(cornerRadius: 3)
                    .fill(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10))
                    .frame(width: 44, height: 6)
                RoundedRectangle(cornerRadius: 3)
                    .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    .frame(width: 66, height: 6)
            }
            .padding(8)
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.055) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.08), lineWidth: 0.75)
            )
    }

    private func iconBadge(_ systemName: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.accentColor.opacity(0.15))
                .frame(width: 28, height: 28)
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.accentColor)
        }
    }

    private func detailRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
            Text(v)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
        }
    }
}
