import AppKit
import SwiftUI
import Combine

/// Custom borderless floating panel (Vorssaint-style) that sits directly below the menu bar icon.
final class FloatingMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
public final class MenuBarController: NSObject, NSWindowDelegate {
    private let state: AppState
    private var statusItem: NSStatusItem!
    private var panel: FloatingMenuPanel!
    private var settingsWindow: NSWindow?
    private var eventMonitor: Any?
    private var cancellables: Set<AnyCancellable> = []
    private var currentPanelHeight: CGFloat = 510

    public init(state: AppState) {
        self.state = state
        super.init()
        setupStatusItem()
        setupPanel()
        observeStateForIcon()
        state.onOpenSettingsWindow = { [weak self] in
            self?.openSettingsWindow()
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        updateMenuBarIcon()
        button.action = #selector(handleStatusButtonClick(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func setupPanel() {
        let contentView = PanelView(state: state) { [weak self] newHeight in
            Task { @MainActor [weak self] in
                self?.resizePanelToFit(height: newHeight)
            }
        }
        let hostingController = NSHostingController(rootView: contentView)

        panel = FloatingMenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: 344, height: currentPanelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentViewController = hostingController
        panel.contentView?.wantsLayer = true
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovableByWindowBackground = false
    }

    /// Dynamically expands/contracts the popover downward from its top menu-bar anchor
    /// whenever the user switches tabs or opens a Fine-Tune disclosure — zero ScrollView needed!
    private func resizePanelToFit(height: CGFloat) {
        let clamped = max(240, min(ceil(height), 780))
        guard abs(clamped - currentPanelHeight) > 1 else { return }
        currentPanelHeight = clamped

        guard let panel else { return }
        var frame = panel.frame
        let topY = frame.maxY
        frame.size.width = 344
        frame.size.height = clamped
        frame.origin.y = topY - clamped

        // Keep top-center anchor synced for future spring animations
        panel.setFrame(frame, display: true, animate: false)
        if let layer = panel.contentView?.layer {
            let b = layer.bounds
            layer.anchorPoint = CGPoint(x: 0.5, y: 1.0)
            layer.position = CGPoint(x: b.midX, y: b.maxY)
        }
    }

    private func observeStateForIcon() {
        Publishers.CombineLatest3(state.$isPowerOn, state.$mode, state.$isSyncRunning)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _ in
                self?.updateMenuBarIcon()
            }
            .store(in: &cancellables)

        state.$appearanceMode
            .receive(on: RunLoop.main)
            .sink { [weak self] mode in
                self?.applyAppearance(mode)
            }
            .store(in: &cancellables)
    }

    private func applyAppearance(_ mode: AppAppearanceMode) {
        let appearance: NSAppearance?
        switch mode {
        case .system: appearance = nil
        case .light:  appearance = NSAppearance(named: .aqua)
        case .dark:   appearance = NSAppearance(named: .darkAqua)
        }
        panel?.appearance = appearance
        settingsWindow?.appearance = appearance
        // Force SwiftUI hosting views to re-resolve dynamic semantic colors immediately
        panel?.contentView?.needsDisplay = true
        settingsWindow?.contentView?.needsDisplay = true
    }

    private func updateMenuBarIcon() {
        guard let button = statusItem.button else { return }
        button.image = MenuBarLogoRenderer.makeTemplateImage(dimmed: !state.isPowerOn)
        button.toolTip = state.isPowerOn ? "LumaSync — On" : "LumaSync — Off"
    }

    // MARK: - Vorssaint-style Settings Window (shows crisp black-on-white Dock icon ONLY while open!)

    public func openSettingsWindow() {
        closePanel()

        if let existing = settingsWindow {
            NSApp.setActivationPolicy(.regular)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 740, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "LumaSync Settings"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.center()
        win.delegate = self
        win.contentViewController = NSHostingController(rootView: SettingsWindowView(state: state))
        self.settingsWindow = win
        applyAppearance(state.appearanceMode)

        // Show crisp black-on-white icon in Dock while Settings is open (just like Vorssaint Settings!)
        NSApp.setActivationPolicy(.regular)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func windowWillClose(_ notification: Notification) {
        if let win = notification.object as? NSWindow, win === settingsWindow {
            // Return to pure background menu-bar-only mode (zero Dock clutter!)
            DispatchQueue.main.async {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }

    // MARK: - First-Launch Background & Launch-at-Login Prompt

    public func presentBackgroundOnboardingIfNeeded() {
        guard !state.hasSeenBackgroundPrompt && !state.launchAtLogin else { return }

        let alert = NSAlert()
        alert.messageText = "Keep LumaSync Running in the Background?"
        alert.informativeText = "LumaSync lives quietly in your menu bar without cluttering your Dock.\n\nEnable Launch at Login so your calibrated monitor lights start automatically every time you turn on your Mac."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Enable & Run in Background")
        alert.addButton(withTitle: "Not Now")

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            state.enableBackgroundAlwaysOn()
        } else {
            state.dismissBackgroundPrompt()
        }
    }

    // MARK: - Menu Bar Interaction

    @objc private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePanel()
            return
        }
        if event.type == .rightMouseUp {
            showQuickContextMenu(from: sender)
        } else {
            togglePanel()
        }
    }

    private func showQuickContextMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()

        let powerItem = NSMenuItem(
            title: state.isPowerOn ? "Turn Lights Off" : "Turn Lights On",
            action: #selector(quickTogglePower),
            keyEquivalent: ""
        )
        powerItem.target = self
        menu.addItem(powerItem)

        let syncItem = NSMenuItem(
            title: state.isSyncRunning ? "Stop Screen Sync" : "Start Screen Sync",
            action: #selector(quickToggleSync),
            keyEquivalent: ""
        )
        syncItem.target = self
        menu.addItem(syncItem)

        let audioItem = NSMenuItem(
            title: state.isAudioRunning ? "Stop Music Visualizer" : "Start Music Visualizer",
            action: #selector(quickToggleAudio),
            keyEquivalent: ""
        )
        audioItem.target = self
        menu.addItem(audioItem)

        menu.addItem(.separator())

        // 1-Click Saved Scenes right in the menu bar context menu
        for scene in state.savedScenes {
            let item = NSMenuItem(title: scene.name, action: #selector(quickApplyScene(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = scene.id
            if state.isPowerOn && state.activeSceneID == scene.id {
                item.state = .on
            }
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "LumaSync Settings…", action: #selector(quickOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit LumaSync", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        button.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func quickTogglePower() { state.togglePower() }
    @objc private func quickToggleSync() { state.toggleScreenSync() }
    @objc private func quickToggleAudio() { state.toggleAudioVisualizer() }
    @objc private func quickApplyScene(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let scene = state.savedScenes.first(where: { $0.id == id }) else { return }
        state.applyScene(scene)
    }
    @objc private func quickOpenSettings() { openSettingsWindow() }
    @objc private func quitApp() { NSApp.terminate(nil) }

    public func togglePanel() {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    public func openPanel() {
        guard let button = statusItem.button,
              let buttonWindow = button.window else { return }

        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let panelSize = panel.frame.size
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero

        var x = buttonRect.midX - panelSize.width / 2
        x = max(screenFrame.minX + 8, min(x, screenFrame.maxX - panelSize.width - 8))
        // Align the popover's top caret arrow directly beneath the menu bar icon!
        state.popoverArrowOffset = buttonRect.midX - (x + panelSize.width / 2)
        let y = buttonRect.minY - panelSize.height - 2

        panel.setFrameOrigin(NSPoint(x: x, y: y))
        state.isPanelVisible = true

        // Prepare crisp top-center spring pop animation anchored below the menu bar icon
        if let contentLayer = panel.contentView?.layer {
            contentLayer.removeAllAnimations()
            panel.contentView?.wantsLayer = true
            let bounds = contentLayer.bounds
            contentLayer.anchorPoint = CGPoint(x: 0.5, y: 1.0)
            contentLayer.position = CGPoint(x: bounds.midX, y: bounds.maxY)

            var startTransform = CATransform3DIdentity
            startTransform = CATransform3DTranslate(startTransform, 0, 10, 0)
            startTransform = CATransform3DScale(startTransform, 0.90, 0.90, 1.0)
            contentLayer.transform = startTransform

            let spring = CASpringAnimation(keyPath: "transform")
            spring.fromValue = NSValue(caTransform3D: startTransform)
            spring.toValue = NSValue(caTransform3D: CATransform3DIdentity)
            spring.mass = 0.85
            spring.stiffness = 380
            spring.damping = 24
            spring.duration = spring.settlingDuration
            contentLayer.transform = CATransform3DIdentity
            contentLayer.add(spring, forKey: "popIn")
        }

        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        startOutsideClickMonitor()
    }

    public func closePanel() {
        stopOutsideClickMonitor()
        state.isPanelVisible = false

        if let contentLayer = panel.contentView?.layer {
            var endTransform = CATransform3DIdentity
            endTransform = CATransform3DTranslate(endTransform, 0, 6, 0)
            endTransform = CATransform3DScale(endTransform, 0.94, 0.94, 1.0)

            let anim = CABasicAnimation(keyPath: "transform")
            anim.fromValue = NSValue(caTransform3D: contentLayer.presentation()?.transform ?? CATransform3DIdentity)
            anim.toValue = NSValue(caTransform3D: endTransform)
            anim.duration = 0.11
            anim.timingFunction = CAMediaTimingFunction(name: .easeIn)
            contentLayer.transform = endTransform
            contentLayer.add(anim, forKey: "popOut")
        }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.11
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.panel.contentView?.layer?.transform = CATransform3DIdentity
                self?.panel.orderOut(nil)
            }
        })
    }

    private func startOutsideClickMonitor() {
        stopOutsideClickMonitor()
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.panel.isVisible, !self.state.isPinned else { return }
                self.closePanel()
            }
        }
    }

    private func stopOutsideClickMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
