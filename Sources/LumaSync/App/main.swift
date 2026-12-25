import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var appState: AppState!
    private var menuBarController: MenuBarController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Guarantee zero Dock icon — pure macOS background menu bar app (like Vorssaint & CleanMyMac)
        NSApp.setActivationPolicy(.accessory)

        appState = AppState()
        menuBarController = MenuBarController(state: appState)

        // Open panel on launch and show background/launch-at-login prompt if not yet configured
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.menuBarController.openPanel()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.menuBarController.presentBackgroundOnboardingIfNeeded()
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            appState?.handleURL(url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
