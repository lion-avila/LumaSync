import Foundation
import SwiftUI
import AppKit
import ServiceManagement
import CoreGraphics

public enum AppAppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case light  = "Light"
    case dark   = "Dark"

    public var id: String { rawValue }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

public enum DefaultStartupMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case lastUsed = "Last Used"
    case color    = "Color & White"
    case sync     = "Ambient Screen Sync"
    case audio    = "Music Visualizer"
    case effects  = "Calibrated Effects"

    public var id: String { rawValue }
}

public enum LightingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case color   = "Color"
    case sync    = "Sync"
    case audio   = "Audio"
    case effects = "Effects"

    public var id: String { rawValue }
}

public enum PanelTab: String, CaseIterable, Identifiable {
    case color   = "Color"
    case sync    = "Sync"
    case audio   = "Audio"
    case effects = "Effects"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .color:   return "paintpalette.fill"
        case .sync:    return "display"
        case .audio:   return "waveform"
        case .effects: return "sparkles"
        }
    }

    public var correspondingMode: LightingMode {
        switch self {
        case .color:   return .color
        case .sync:    return .sync
        case .audio:   return .audio
        case .effects: return .effects
        }
    }
}

public struct FavoriteSwatch: Codable, Equatable, Identifiable, Sendable {
    public var id: String { hex }
    public var name: String
    public var hex: String
    public var isWhite: Bool
    public var kelvin: Double?

    public init(name: String, hex: String, isWhite: Bool = false, kelvin: Double? = nil) {
        self.name = name
        self.hex = hex
        self.isWhite = isWhite
        self.kelvin = kelvin
    }
}

public struct SavedScene: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var name: String
    public var icon: String
    public var mode: LightingMode
    public var solidColor: RGBColor
    public var isWhiteMode: Bool
    public var kelvin: Double
    public var brightness: Double
    public var syncMode: SyncSamplingMode
    public var audioStyle: AudioVisualizerStyle
    public var effect: AmbientEffect

    public static let defaultScenes: [SavedScene] = [
        SavedScene(
            name: "Work White",
            icon: "sun.max.fill",
            mode: .color,
            solidColor: .white,
            isWhiteMode: true,
            kelvin: 6500,
            brightness: 0.90,
            syncMode: .ambientEdge,
            audioStyle: .spectrumMirror,
            effect: .aurora
        ),
        SavedScene(
            name: "Night Warm",
            icon: "moon.fill",
            mode: .color,
            solidColor: RGBColor.fromKelvin(2700),
            isWhiteMode: true,
            kelvin: 2700,
            brightness: 0.55,
            syncMode: .ambientEdge,
            audioStyle: .chillAmbient,
            effect: .nightFocus
        ),
        SavedScene(
            name: "Movie Sync",
            icon: "film.fill",
            mode: .sync,
            solidColor: .white,
            isWhiteMode: true,
            kelvin: 4500,
            brightness: 0.95,
            syncMode: .cinemaCrop,
            audioStyle: .spectrumMirror,
            effect: .aurora
        ),
        SavedScene(
            name: "Music Bass",
            icon: "waveform",
            mode: .audio,
            solidColor: RGBColor(hex: "#FF5E62"),
            isWhiteMode: false,
            kelvin: 4500,
            brightness: 0.90,
            syncMode: .ambientEdge,
            audioStyle: .bassPulse,
            effect: .aurora
        )
    ]
}

public struct PersistedSettings: Codable {
    public var isPowerOn: Bool = true
    public var mode: LightingMode = .color
    public var solidColor: RGBColor = RGBColor.fromKelvin(4500)
    public var kelvin: Double = 4500
    public var isWhiteMode: Bool = true
    public var brightness: Double = 0.85
    public var selectedEffect: AmbientEffect = .aurora
    public var effectSpeed: Double = 0.45
    public var calibration: ColorCalibrationProfile = .balancedLED
    public var layout: StripLayoutConfig = StripLayoutConfig(ledCount: 65, edgeCount: 3, direction: .counterClockwise)
    public var syncParams: SyncParameters = SyncParameters()
    public var audioParams: AudioVisualizerParams? = AudioVisualizerParams()
    public var selectedDisplayID: UInt32? = nil
    public var autoOffOnSleep: Bool = true
    public var autoRestoreOnWake: Bool = true
    public var smoothTransitions: Bool = true
    public var appearanceMode: AppAppearanceMode? = .system
    public var useLiquidGlass: Bool? = true
    public var hasSeenBackgroundPrompt: Bool? = false
    public var defaultStartupMode: DefaultStartupMode? = .lastUsed
    public var favoriteSwatches: [FavoriteSwatch]? = nil
    public var savedScenes: [SavedScene]? = nil
    public var activeSceneID: UUID? = nil
    public var hotKeyConfig: HotKeyConfig? = nil
    public var appProfilesConfig: AppProfilesConfig? = nil
    public var circadianConfig: CircadianConfig? = nil
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var selectedTab: PanelTab = .color
    @Published public var isPinned: Bool = false
    @Published public var popoverArrowOffset: CGFloat = 0
    @Published public var favoriteSwatches: [FavoriteSwatch] = [
        FavoriteSwatch(name: "Warm", hex: "#FF8C3B"),
        FavoriteSwatch(name: "Sunset", hex: "#FF4D4D"),
        FavoriteSwatch(name: "Violet", hex: "#8B5CF6"),
        FavoriteSwatch(name: "Sky", hex: "#0EA5E9"),
        FavoriteSwatch(name: "Mint", hex: "#10B981")
    ]
    public var isPanelVisible: Bool = true {
        didSet { syncSnapshot() }
    }

    @Published public var connectionState: HIDConnectionState = .disconnected
    @Published public var deviceInfo: RobobloqDeviceInfo?

    @Published public var isPowerOn: Bool = true
    @Published public var mode: LightingMode = .color

    // Color / White controls
    @Published public var solidColor: RGBColor = RGBColor.fromKelvin(4500)
    @Published public var kelvin: Double = 4500
    @Published public var isWhiteMode: Bool = true
    @Published public var brightness: Double = 0.85

    // Effects
    @Published public var selectedEffect: AmbientEffect = .aurora
    @Published public var effectSpeed: Double = 0.45

    // Calibration (fixes the blue-white tint!)
    @Published public var calibration: ColorCalibrationProfile = .balancedLED
    @Published public var isCalibrationWhiteTestActive: Bool = false

    // Layout & Screen Sync
    @Published public var layout: StripLayoutConfig = StripLayoutConfig(ledCount: 65, edgeCount: 3, direction: .counterClockwise)
    @Published public var syncParams: SyncParameters = SyncParameters()
    @Published public var availableDisplays: [DisplayOption] = []
    @Published public var selectedDisplayID: CGDirectDisplayID? = nil
    @Published public var isSyncRunning: Bool = false
    @Published public var liveSyncFPS: Double = 0
    @Published public var syncError: String? = nil
    @Published public var hasScreenPermission: Bool = ScreenSyncEngine.hasScreenRecordingPermission()

    // Music / Audio Visualizer
    @Published public var audioParams: AudioVisualizerParams = AudioVisualizerParams()
    @Published public var isAudioRunning: Bool = false
    @Published public var audioSpectrumBars: [Double] = Array(repeating: 0, count: 12)
    @Published public var audioError: String? = nil

    // Automation & Behavior
    @Published public var autoOffOnSleep: Bool = true
    @Published public var autoRestoreOnWake: Bool = true
    @Published public var smoothTransitions: Bool = true
    @Published public var launchAtLogin: Bool = false
    @Published public var appearanceMode: AppAppearanceMode = .system
    @Published public var useLiquidGlass: Bool = true
    @Published public var hasSeenBackgroundPrompt: Bool = false
    @Published public var defaultStartupMode: DefaultStartupMode = .lastUsed
    @Published public var savedScenes: [SavedScene] = SavedScene.defaultScenes
    @Published public var activeSceneID: UUID? = nil
    @Published public var hotKeyConfig: HotKeyConfig = HotKeyConfig()
    @Published public var appProfilesConfig: AppProfilesConfig = AppProfilesConfig()
    @Published public var circadianConfig: CircadianConfig = CircadianConfig()

    public var onOpenSettingsWindow: (() -> Void)?

    // Real-time preview strip for the Monitor Visualizer UI (in perceptual sRGB)
    @Published public var previewLEDs: [RGBColor] = Array(repeating: RGBColor.fromKelvin(4500), count: 65)

    private nonisolated let hid = HIDController()
    private let screenSync = ScreenSyncEngine()
    private let audioVisualizer = AudioVisualizerEngine()
    private let effects = EffectsEngine()
    private let hotKeyManager = GlobalHotKeyManager()
    private let appProfileMonitor = AppProfileMonitor()
    private let circadianController = CircadianController()

    // Thread-safe render snapshot so ScreenSync & Effects send HID directly off the main thread!
    private struct OutputSnapshot {
        var isPowerOn: Bool = true
        var mode: LightingMode = .color
        var calibration: ColorCalibrationProfile = .balancedLED
        var brightness: Double = 0.85
        var isPanelVisible: Bool = true
    }
    private nonisolated let snapshotLock = NSLock()
    private nonisolated(unsafe) var outputSnapshot = OutputSnapshot()
    private nonisolated(unsafe) var lastPreviewUpdate: CFTimeInterval = 0

    private var wasOnBeforeSleep: Bool = false
    private var saveWorkItem: DispatchWorkItem?
    private var fadeTask: Task<Void, Never>?
    private var syncTask: Task<Void, Never>?
    private var syncGeneration: UInt64 = 0
    private var audioTask: Task<Void, Never>?
    private var audioGeneration: UInt64 = 0

    private let settingsURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("LumaSync", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("settings.json")
    }()

    public init() {
        loadSettings()
        syncSnapshot()
        refreshLaunchAtLoginState()
        setupCallbacks()
        setupAutomation()
        setupSleepWakeObservers()
        previewLEDs = Array(repeating: isPowerOn ? solidColor : .black, count: layout.ledCount)

        hid.start()
        hasScreenPermission = ScreenSyncEngine.hasScreenRecordingPermission()
        if hasScreenPermission || mode == .sync {
            Task {
                await refreshDisplays()
            }
        }
    }

    // MARK: - Setup

    private func setupCallbacks() {
        hid.onStateChanged = { [weak self] newState in
            guard let self else { return }
            self.connectionState = newState
            if case .connected(let info) = newState {
                self.deviceInfo = info
                if info.lampsAmount > 0 && info.lampsAmount <= 254 {
                    // Sync hardware-reported LED count if user hasn't customized away
                    if self.layout.ledCount != info.lampsAmount {
                        self.layout.ledCount = info.lampsAmount
                    }
                }
                self.applyCurrentOutput()
            }
        }

        screenSync.onLEDFrame = { [weak self] frame in
            self?.handleDynamicFrameOffMain(frame)
        }

        screenSync.onFPSUpdate = { [weak self] fps in
            self?.liveSyncFPS = fps
        }

        screenSync.onError = { [weak self] msg in
            self?.syncError = msg
            self?.isSyncRunning = false
        }

        effects.onLEDFrame = { [weak self] frame in
            self?.handleDynamicFrameOffMain(frame)
        }

        audioVisualizer.onLEDFrame = { [weak self] frame in
            self?.handleDynamicFrameOffMain(frame)
        }

        audioVisualizer.onSpectrumBars = { [weak self] bars in
            guard let self, self.isPanelVisible else { return }
            self.audioSpectrumBars = bars
        }

        audioVisualizer.onError = { [weak self] msg in
            self?.audioError = msg
            self?.isAudioRunning = false
        }
    }

    private func setupAutomation() {
        hotKeyManager.onAction = { [weak self] action in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch action {
                case .togglePower:
                    self.togglePower()
                case .toggleSync:
                    self.toggleScreenSync()
                case .toggleAudio:
                    self.toggleAudioVisualizer()
                case .brightnessUp:
                    self.setBrightness(min(1.0, self.brightness + 0.10))
                case .brightnessDown:
                    self.setBrightness(max(0.05, self.brightness - 0.10))
                }
            }
        }
        hotKeyManager.apply(hotKeyConfig)

        appProfileMonitor.onRuleMatched = { [weak self] rule in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applyAppProfileAction(rule.action)
            }
        }
        appProfileMonitor.updateConfig(appProfilesConfig)

        circadianController.onApply = { [weak self] targetKelvin, targetNightBr in
            Task { @MainActor [weak self] in
                guard let self, self.isPowerOn, self.mode == .color, self.isWhiteMode else { return }
                self.kelvin = targetKelvin
                self.solidColor = RGBColor.fromKelvin(targetKelvin)
                if let br = targetNightBr, self.brightness > br {
                    self.brightness = br
                }
                self.syncSnapshot()
                self.pushSolidColor(self.solidColor)
            }
        }
        circadianController.updateConfig(circadianConfig, applyImmediately: false)
    }

    private func applyAppProfileAction(_ action: AppProfileAction) {
        switch action {
        case .syncAutoCrop:
            var p = syncParams; p.mode = .cinemaCrop; updateSyncParams(p)
            selectedTab = .sync
            setMode(.sync)
        case .syncAmbient:
            var p = syncParams; p.mode = .ambientEdge; updateSyncParams(p)
            selectedTab = .sync
            setMode(.sync)
        case .musicViz:
            selectedTab = .audio
            setMode(.audio)
        case .whiteLight:
            selectedTab = .color
            kelvin = 6500
            setSolidColor(.white, isWhite: true)
        case .warmLight:
            selectedTab = .color
            setKelvin(2700)
        case .turnOff:
            setPower(false)
        }
    }

    private func setupSleepWakeObservers() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleSystemSleep() }
        }
        nc.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleSystemSleep() }
        }
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleSystemWake() }
        }
        nc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleSystemWake() }
        }
    }

    private func handleSystemSleep() {
        guard autoOffOnSleep else { return }
        if isPowerOn {
            wasOnBeforeSleep = true
            stopActiveEngines()
            hid.turnOff(lampsAmount: layout.ledCount)
        }
    }

    private func handleSystemWake() {
        guard autoRestoreOnWake else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            if !self.connectionState.isConnected {
                self.hid.reconnect()
            }
            if self.wasOnBeforeSleep && self.isPowerOn {
                self.wasOnBeforeSleep = false
                self.applyCurrentOutput()
            }
        }
    }

    // MARK: - Actions

    public func reconnectDevice() {
        hid.reconnect()
    }

    public func takeOverFromLegacySyncLight() {
        hid.quitLegacySyncLightAndReconnect()
    }

    public func togglePower() {
        setPower(!isPowerOn)
    }

    public func setPower(_ on: Bool) {
        isPowerOn = on
        isCalibrationWhiteTestActive = false
        syncSnapshot()
        scheduleSave()

        if !on {
            stopActiveEngines()
            if smoothTransitions {
                fadeOutAndTurnOff()
            } else {
                previewLEDs = Array(repeating: .black, count: layout.ledCount)
                hid.turnOff(lampsAmount: layout.ledCount)
            }
        } else {
            applyCurrentOutput()
        }
    }

    public func setMode(_ newMode: LightingMode) {
        isCalibrationWhiteTestActive = false
        mode = newMode
        if !isPowerOn {
            isPowerOn = true
        }
        syncSnapshot()
        scheduleSave()
        applyCurrentOutput()
    }

    public func setSolidColor(_ color: RGBColor, isWhite: Bool = false) {
        isCalibrationWhiteTestActive = false
        activeSceneID = nil
        solidColor = color
        isWhiteMode = isWhite
        if mode != .color {
            mode = .color
            syncSnapshot()
            stopActiveEngines()
        }
        if !isPowerOn {
            isPowerOn = true
        }
        syncSnapshot()
        scheduleSave()
        pushSolidColor(color)
    }

    public func setKelvin(_ k: Double) {
        kelvin = min(9000, max(1800, k))
        setSolidColor(RGBColor.fromKelvin(kelvin), isWhite: true)
    }

    public func setBrightness(_ val: Double) {
        brightness = min(1.0, max(0.02, val))
        syncSnapshot()
        scheduleSave()
        if isPowerOn {
            if isCalibrationWhiteTestActive {
                pushSolidColor(.white)
            } else if mode == .color {
                pushSolidColor(solidColor)
            }
            // For sync & effects, next frame picks up updated brightness automatically
        }
    }

    public func selectEffect(_ effect: AmbientEffect) {
        isCalibrationWhiteTestActive = false
        activeSceneID = nil
        selectedEffect = effect
        mode = .effects
        if !isPowerOn {
            isPowerOn = true
        }
        syncSnapshot()
        scheduleSave()
        applyCurrentOutput()
    }

    public func setEffectSpeed(_ spd: Double) {
        effectSpeed = min(1.0, max(0.05, spd))
        effects.update(effect: selectedEffect, ledCount: layout.ledCount, speed: effectSpeed, accentColor: solidColor)
        scheduleSave()
    }

    public func updateCalibration(_ profile: ColorCalibrationProfile) {
        calibration = profile
        syncSnapshot()
        scheduleSave()
        if isCalibrationWhiteTestActive {
            pushSolidColor(.white)
        } else if isPowerOn && mode == .color {
            pushSolidColor(solidColor)
        }
    }

    public func toggleCalibrationWhiteTest() {
        isCalibrationWhiteTestActive.toggle()
        if isCalibrationWhiteTestActive {
            stopActiveEngines()
            isPowerOn = true
            syncSnapshot()
            pushSolidColor(.white)
        } else {
            applyCurrentOutput()
        }
    }

    public func updateLayout(_ newLayout: StripLayoutConfig) {
        layout = newLayout
        screenSync.updateConfig(layout: layout, params: syncParams)
        audioVisualizer.updateConfig(layout: layout, params: audioParams, accentColor: solidColor)
        effects.update(effect: selectedEffect, ledCount: layout.ledCount, speed: effectSpeed, accentColor: solidColor)
        if previewLEDs.count != layout.ledCount {
            previewLEDs = Array(repeating: isPowerOn ? solidColor : .black, count: layout.ledCount)
        }
        scheduleSave()
        if isPowerOn && mode == .color {
            pushSolidColor(solidColor)
        }
    }

    public func updateSyncParams(_ newParams: SyncParameters) {
        let fpsChanged = newParams.targetFPS != syncParams.targetFPS
        syncParams = newParams
        screenSync.updateConfig(layout: layout, params: syncParams)
        scheduleSave()
        if fpsChanged && isSyncRunning {
            startScreenSync()
        }
    }

    public func selectDisplay(_ id: CGDirectDisplayID) {
        selectedDisplayID = id
        scheduleSave()
        if isSyncRunning {
            startScreenSync()
        }
    }

    public func refreshDisplays() async {
        hasScreenPermission = ScreenSyncEngine.hasScreenRecordingPermission()
        let displays = await screenSync.fetchDisplays()
        availableDisplays = displays
        if selectedDisplayID == nil || !displays.contains(where: { $0.id == selectedDisplayID }) {
            selectedDisplayID = displays.first(where: { $0.isMain })?.id ?? displays.first?.id
        }
    }

    public func requestScreenPermissionAndOpenSettings() {
        _ = ScreenSyncEngine.requestScreenRecordingPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    public func toggleScreenSync() {
        activeSceneID = nil
        if isSyncRunning || mode == .sync {
            stopScreenSync()
            mode = .color
            syncSnapshot()
            scheduleSave()
            applyCurrentOutput()
        } else {
            setMode(.sync)
        }
    }

    public func toggleAudioVisualizer() {
        activeSceneID = nil
        if isAudioRunning || mode == .audio {
            stopAudioVisualizer()
            mode = .color
            syncSnapshot()
            scheduleSave()
            applyCurrentOutput()
        } else {
            setMode(.audio)
        }
    }

    public func toggleColorMode() {
        if mode == .color && isPowerOn {
            setPower(false)
        } else {
            setMode(.color)
        }
    }

    public func toggleEffects() {
        if mode == .effects && isPowerOn {
            effects.stop()
            mode = .color
            syncSnapshot()
            scheduleSave()
            applyCurrentOutput()
        } else {
            setMode(.effects)
        }
    }

    public func updateAudioParams(_ newParams: AudioVisualizerParams, restartIfRunning: Bool = false) {
        audioParams = newParams
        audioVisualizer.updateConfig(layout: layout, params: audioParams, accentColor: solidColor)
        scheduleSave()
        if restartIfRunning && isAudioRunning {
            startAudioVisualizer()
        }
    }

    public func saveCurrentAsFavorite() {
        let hex = solidColor.hexString
        guard !favoriteSwatches.contains(where: { $0.hex.caseInsensitiveCompare(hex) == .orderedSame }) else {
            return
        }
        let label = isWhiteMode ? "\(Int(round(kelvin)))K" : hex
        favoriteSwatches.append(FavoriteSwatch(name: label, hex: hex, isWhite: isWhiteMode, kelvin: isWhiteMode ? kelvin : nil))
        if favoriteSwatches.count > 10 {
            favoriteSwatches.removeFirst()
        }
        scheduleSave()
    }

    public func removeFavorite(_ swatch: FavoriteSwatch) {
        favoriteSwatches.removeAll { $0.id == swatch.id }
        scheduleSave()
    }

    public func applyFavorite(_ swatch: FavoriteSwatch) {
        if swatch.isWhite, let k = swatch.kelvin {
            setKelvin(k)
        } else {
            setSolidColor(RGBColor(hex: swatch.hex), isWhite: swatch.isWhite)
        }
    }

    // MARK: - Saved Scenes

    public func applyScene(_ scene: SavedScene) {
        activeSceneID = scene.id
        brightness = scene.brightness
        isWhiteMode = scene.isWhiteMode
        kelvin = scene.kelvin
        solidColor = scene.solidColor

        switch scene.mode {
        case .color:
            selectedTab = .color
            setMode(.color)
        case .sync:
            var p = syncParams
            p.mode = scene.syncMode
            syncParams = p
            screenSync.updateConfig(layout: layout, params: syncParams)
            selectedTab = .sync
            setMode(.sync)
        case .audio:
            var p = audioParams
            p.style = scene.audioStyle
            audioParams = p
            audioVisualizer.updateConfig(layout: layout, params: audioParams, accentColor: solidColor)
            selectedTab = .audio
            setMode(.audio)
        case .effects:
            selectedEffect = scene.effect
            selectedTab = .effects
            setMode(.effects)
        }
        scheduleSave()
    }

    public func saveCurrentAsScene(name: String, icon: String? = nil) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let resolvedIcon: String
        if let custom = icon, !custom.isEmpty {
            resolvedIcon = custom
        } else {
            switch mode {
            case .color:   resolvedIcon = isWhiteMode ? "sun.max.fill" : "paintpalette.fill"
            case .sync:    resolvedIcon = "display"
            case .audio:   resolvedIcon = "waveform"
            case .effects: resolvedIcon = selectedEffect.icon
            }
        }
        let scene = SavedScene(
            name: trimmed,
            icon: resolvedIcon,
            mode: mode,
            solidColor: solidColor,
            isWhiteMode: isWhiteMode,
            kelvin: kelvin,
            brightness: brightness,
            syncMode: syncParams.mode,
            audioStyle: audioParams.style,
            effect: selectedEffect
        )
        savedScenes.append(scene)
        activeSceneID = scene.id
        scheduleSave()
    }

    public func editScene(_ scene: SavedScene, name: String, icon: String, updateLights: Bool) {
        guard let idx = savedScenes.firstIndex(where: { $0.id == scene.id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            savedScenes[idx].name = trimmed
        }
        if !icon.isEmpty {
            savedScenes[idx].icon = icon
        }
        if updateLights {
            savedScenes[idx].mode = mode
            savedScenes[idx].solidColor = solidColor
            savedScenes[idx].isWhiteMode = isWhiteMode
            savedScenes[idx].kelvin = kelvin
            savedScenes[idx].brightness = brightness
            savedScenes[idx].syncMode = syncParams.mode
            savedScenes[idx].audioStyle = audioParams.style
            savedScenes[idx].effect = selectedEffect
            activeSceneID = scene.id
        }
        scheduleSave()
    }

    public func overwriteScene(_ scene: SavedScene) {
        guard let idx = savedScenes.firstIndex(where: { $0.id == scene.id }) else { return }
        savedScenes[idx].mode = mode
        savedScenes[idx].solidColor = solidColor
        savedScenes[idx].isWhiteMode = isWhiteMode
        savedScenes[idx].kelvin = kelvin
        savedScenes[idx].brightness = brightness
        savedScenes[idx].syncMode = syncParams.mode
        savedScenes[idx].audioStyle = audioParams.style
        savedScenes[idx].effect = selectedEffect
        activeSceneID = scene.id
        scheduleSave()
    }

    public func removeScene(_ scene: SavedScene) {
        savedScenes.removeAll { $0.id == scene.id }
        if activeSceneID == scene.id { activeSceneID = nil }
        scheduleSave()
    }

    // MARK: - Automation Config Updaters

    public func updateHotKeyConfig(_ newConfig: HotKeyConfig) {
        hotKeyConfig = newConfig
        hotKeyManager.apply(newConfig)
        scheduleSave()
    }

    public func updateAppProfilesConfig(_ newConfig: AppProfilesConfig) {
        appProfilesConfig = newConfig
        appProfileMonitor.updateConfig(newConfig)
        scheduleSave()
    }

    public func updateCircadianConfig(_ newConfig: CircadianConfig) {
        circadianConfig = newConfig
        circadianController.updateConfig(newConfig, applyImmediately: true)
        scheduleSave()
    }

    // MARK: - URL Scheme Automation (lumasync://...)

    public func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "lumasync" else { return }
        let host = (url.host ?? "").lowercased()
        let parts = url.pathComponents.filter { $0 != "/" }
        let arg = parts.first?.removingPercentEncoding ?? ""

        switch host {
        case "on":
            setPower(true)
        case "off":
            setPower(false)
        case "toggle":
            togglePower()
        case "sync":
            setMode(.sync)
        case "audio":
            setMode(.audio)
        case "mode":
            switch arg.lowercased() {
            case "color":   selectedTab = .color;   setMode(.color)
            case "sync":    selectedTab = .sync;    setMode(.sync)
            case "audio":   selectedTab = .audio;   setMode(.audio)
            case "effects": selectedTab = .effects; setMode(.effects)
            default: break
            }
        case "kelvin":
            if let k = Double(arg) {
                selectedTab = .color
                setKelvin(k)
            }
        case "color":
            if !arg.isEmpty {
                selectedTab = .color
                setSolidColor(RGBColor(hex: arg), isWhite: false)
            }
        case "brightness":
            if let pct = Double(arg) {
                setBrightness(pct > 1.0 ? pct / 100.0 : pct)
            }
        case "scene":
            if let found = savedScenes.first(where: { $0.name.caseInsensitiveCompare(arg) == .orderedSame }) {
                applyScene(found)
            }
        case "effect":
            if let fx = AmbientEffect.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(arg) == .orderedSame }) {
                selectedTab = .effects
                selectEffect(fx)
            }
        default:
            break
        }
    }

    public func setAppearanceMode(_ mode: AppAppearanceMode) {
        appearanceMode = mode
        scheduleSave()
    }

    public func openSettingsWindow() {
        onOpenSettingsWindow?()
    }

    public func enableBackgroundAlwaysOn() {
        setLaunchAtLogin(true)
        hasSeenBackgroundPrompt = true
        scheduleSave()
    }

    public func dismissBackgroundPrompt() {
        hasSeenBackgroundPrompt = true
        scheduleSave()
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func refreshLaunchAtLoginState() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Output Pipeline

    public func applyCurrentOutput() {
        fadeTask?.cancel()
        syncSnapshot()
        guard isPowerOn else {
            stopActiveEngines()
            hid.turnOff(lampsAmount: layout.ledCount)
            previewLEDs = Array(repeating: .black, count: layout.ledCount)
            return
        }

        if isCalibrationWhiteTestActive {
            stopActiveEngines()
            pushSolidColor(.white)
            return
        }

        switch mode {
        case .color:
            stopActiveEngines()
            pushSolidColor(solidColor)
        case .effects:
            stopScreenSync()
            stopAudioVisualizer()
            effects.start(effect: selectedEffect, ledCount: layout.ledCount, speed: effectSpeed, accentColor: solidColor)
        case .sync:
            effects.stop()
            stopAudioVisualizer()
            startScreenSync()
        case .audio:
            effects.stop()
            stopScreenSync()
            startAudioVisualizer()
        }
    }

    private func stopActiveEngines() {
        effects.stop()
        if isSyncRunning {
            stopScreenSync()
        }
        if isAudioRunning {
            stopAudioVisualizer()
        }
    }

    private func startAudioVisualizer() {
        audioError = nil
        audioGeneration &+= 1
        let myGen = audioGeneration
        audioTask?.cancel()
        audioTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.audioVisualizer.start(layout: self.layout, params: self.audioParams, accentColor: self.solidColor)
                if myGen != self.audioGeneration || self.mode != .audio || !self.isPowerOn {
                    await self.audioVisualizer.stop()
                    return
                }
                self.isAudioRunning = true
            } catch {
                guard myGen == self.audioGeneration else { return }
                self.isAudioRunning = false
                self.audioError = self.audioParams.source == .systemAudio
                    ? "Grant System Audio Recording in System Settings → Privacy & Security."
                    : "Grant Microphone access in System Settings, then retry."
            }
        }
    }

    private func stopAudioVisualizer() {
        audioGeneration &+= 1
        audioTask?.cancel()
        audioTask = nil
        isAudioRunning = false
        audioSpectrumBars = Array(repeating: 0, count: 12)
        // Immediately halt render timer & callback before switching back to Color mode
        audioVisualizer.cancelOutputImmediately()
        Task {
            await audioVisualizer.stop()
        }
    }

    private func startScreenSync() {
        syncError = nil
        hasScreenPermission = ScreenSyncEngine.hasScreenRecordingPermission()
        syncGeneration &+= 1
        let myGen = syncGeneration
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.screenSync.start(displayID: self.selectedDisplayID, layout: self.layout, params: self.syncParams)
                // If user rapidly toggled Off/Color while SCStream was initializing, tear it right back down!
                if myGen != self.syncGeneration || self.mode != .sync || !self.isPowerOn {
                    await self.screenSync.stop()
                    return
                }
                self.isSyncRunning = true
                self.hasScreenPermission = true
            } catch {
                guard myGen == self.syncGeneration else { return }
                self.isSyncRunning = false
                self.hasScreenPermission = ScreenSyncEngine.hasScreenRecordingPermission()
                self.syncError = "Grant Screen Recording permission in System Settings, then retry."
            }
        }
    }

    private func stopScreenSync() {
        syncGeneration &+= 1
        syncTask?.cancel()
        syncTask = nil
        isSyncRunning = false
        liveSyncFPS = 0
        // Synchronously block any in-flight ScreenCaptureKit frames from overwriting Color mode
        screenSync.cancelOutputImmediately()
        Task {
            await screenSync.stop()
        }
    }

    private func syncSnapshot() {
        let p = isPowerOn
        let m = mode
        let c = calibration
        let b = brightness
        let v = isPanelVisible
        snapshotLock.withLock {
            outputSnapshot = OutputSnapshot(isPowerOn: p, mode: m, calibration: c, brightness: b, isPanelVisible: v)
        }
    }

    private func pushSolidColor(_ color: RGBColor) {
        let (r, g, b) = calibration.transform(color, brightness: brightness)
        hid.setSolidColor(r: r, g: g, b: b, lampsAmount: layout.ledCount)
        let visColor = RGBColor(r: color.r * brightness, g: color.g * brightness, b: color.b * brightness)
        previewLEDs = Array(repeating: visColor, count: layout.ledCount)
    }

    /// Runs directly on the ScreenSync / Audio / Effects background queue — sends HID with zero Main-Thread hops!
    /// Drops any trailing frame immediately if the user switched back to Color mode or turned power off.
    nonisolated private func handleDynamicFrameOffMain(_ frame: [RGBColor]) {
        let snap: OutputSnapshot = snapshotLock.withLock { outputSnapshot }
        guard snap.isPowerOn, snap.mode != .color else { return }

        let hwBytes = frame.map { snap.calibration.transform($0, brightness: snap.brightness) }
        hid.setPerLEDColors(hwBytes)

        // Only update SwiftUI Monitor Visualizer when the popover panel is actually open!
        guard snap.isPanelVisible else { return }
        let now = CACurrentMediaTime()
        let shouldUpdateUI: Bool = snapshotLock.withLock {
            if now - lastPreviewUpdate >= 0.05 {
                lastPreviewUpdate = now
                return true
            }
            return false
        }
        if shouldUpdateUI {
            let br = snap.brightness
            let vis = frame.map { RGBColor(r: $0.r * br, g: $0.g * br, b: $0.b * br) }
            Task { @MainActor [weak self] in
                self?.previewLEDs = vis
            }
        }
    }

    private func fadeOutAndTurnOff() {
        fadeTask?.cancel()
        let startColor = solidColor
        let startBr = brightness
        let count = layout.ledCount
        fadeTask = Task { [weak self] in
            guard let self else { return }
            let steps = 10
            for step in (0..<steps).reversed() {
                if Task.isCancelled { return }
                let factor = Double(step) / Double(steps)
                let (r, g, b) = self.calibration.transform(startColor, brightness: startBr * factor)
                self.hid.setSolidColor(r: r, g: g, b: b, lampsAmount: count)
                self.previewLEDs = Array(repeating: RGBColor(r: startColor.r * startBr * factor, g: startColor.g * startBr * factor, b: startColor.b * startBr * factor), count: count)
                try? await Task.sleep(nanoseconds: 22_000_000)
            }
            self.hid.turnOff(lampsAmount: count)
            self.previewLEDs = Array(repeating: .black, count: count)
        }
    }

    // MARK: - Persistence (Clean single JSON file, no .tmp clutter!)

    public func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveSettingsNow()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: item)
    }

    private func saveSettingsNow() {
        let model = PersistedSettings(
            isPowerOn: isPowerOn,
            mode: mode,
            solidColor: solidColor,
            kelvin: kelvin,
            isWhiteMode: isWhiteMode,
            brightness: brightness,
            selectedEffect: selectedEffect,
            effectSpeed: effectSpeed,
            calibration: calibration,
            layout: layout,
            syncParams: syncParams,
            audioParams: audioParams,
            selectedDisplayID: selectedDisplayID,
            autoOffOnSleep: autoOffOnSleep,
            autoRestoreOnWake: autoRestoreOnWake,
            smoothTransitions: smoothTransitions,
            appearanceMode: appearanceMode,
            useLiquidGlass: useLiquidGlass,
            hasSeenBackgroundPrompt: hasSeenBackgroundPrompt,
            defaultStartupMode: defaultStartupMode,
            favoriteSwatches: favoriteSwatches,
            savedScenes: savedScenes,
            activeSceneID: activeSceneID,
            hotKeyConfig: hotKeyConfig,
            appProfilesConfig: appProfilesConfig,
            circadianConfig: circadianConfig
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(model) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }

    private func loadSettings() {
        guard let data = try? Data(contentsOf: settingsURL),
              let model = try? JSONDecoder().decode(PersistedSettings.self, from: data) else {
            return
        }
        isPowerOn = model.isPowerOn
        mode = model.mode
        solidColor = model.solidColor
        kelvin = model.kelvin
        isWhiteMode = model.isWhiteMode
        brightness = model.brightness
        selectedEffect = model.selectedEffect
        effectSpeed = model.effectSpeed
        calibration = model.calibration
        layout = model.layout
        syncParams = model.syncParams
        audioParams = model.audioParams ?? AudioVisualizerParams()
        selectedDisplayID = model.selectedDisplayID
        autoOffOnSleep = model.autoOffOnSleep
        autoRestoreOnWake = model.autoRestoreOnWake
        smoothTransitions = model.smoothTransitions
        appearanceMode = model.appearanceMode ?? .system
        useLiquidGlass = model.useLiquidGlass ?? true
        hasSeenBackgroundPrompt = model.hasSeenBackgroundPrompt ?? false
        defaultStartupMode = model.defaultStartupMode ?? .lastUsed
        if let savedFavs = model.favoriteSwatches, !savedFavs.isEmpty {
            favoriteSwatches = savedFavs
        }
        if let scenes = model.savedScenes, !scenes.isEmpty {
            savedScenes = scenes
        }
        if let savedActiveID = model.activeSceneID,
           savedScenes.contains(where: { $0.id == savedActiveID }) {
            activeSceneID = savedActiveID
        }
        if let hk = model.hotKeyConfig {
            hotKeyConfig = hk
        }
        if let ap = model.appProfilesConfig {
            appProfilesConfig = ap
        }
        if let cc = model.circadianConfig {
            circadianConfig = cc
        }

        // Apply configured default startup mode (if not "Last Used")
        switch defaultStartupMode {
        case .lastUsed:
            // Restore the exact last-used Saved Scene if one was active
            if let lastID = activeSceneID,
               let scene = savedScenes.first(where: { $0.id == lastID }) {
                mode = scene.mode
                solidColor = scene.solidColor
                isWhiteMode = scene.isWhiteMode
                kelvin = scene.kelvin
                brightness = scene.brightness
                syncParams.mode = scene.syncMode
                audioParams.style = scene.audioStyle
                selectedEffect = scene.effect
                switch scene.mode {
                case .color:   selectedTab = .color
                case .sync:    selectedTab = .sync
                case .audio:   selectedTab = .audio
                case .effects: selectedTab = .effects
                }
            }
        case .color:    activeSceneID = nil; mode = .color;   selectedTab = .color
        case .sync:     activeSceneID = nil; mode = .sync;    selectedTab = .sync
        case .audio:    activeSceneID = nil; mode = .audio;   selectedTab = .audio
        case .effects:  activeSceneID = nil; mode = .effects; selectedTab = .effects
        }
    }
}
