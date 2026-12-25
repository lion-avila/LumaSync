import Foundation
import AppKit

public enum AppProfileAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case syncAutoCrop = "Screen Sync (Auto Crop)"
    case syncAmbient  = "Screen Sync (Edge)"
    case musicViz     = "Music Visualizer"
    case whiteLight   = "Calibrated White"
    case warmLight    = "Warm White (2700K)"
    case turnOff      = "Turn Lights Off"

    public var id: String { rawValue }
}

public struct AppProfileRule: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var appName: String
    public var bundleIdentifier: String
    public var action: AppProfileAction
    public var isEnabled: Bool = true

    public init(appName: String, bundleIdentifier: String, action: AppProfileAction, isEnabled: Bool = true) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.action = action
        self.isEnabled = isEnabled
    }

    public static let defaultRules: [AppProfileRule] = [
        AppProfileRule(appName: "VLC", bundleIdentifier: "org.videolan.vlc", action: .syncAutoCrop),
        AppProfileRule(appName: "IINA", bundleIdentifier: "com.colliderli.iina", action: .syncAutoCrop),
        AppProfileRule(appName: "QuickTime Player", bundleIdentifier: "com.apple.QuickTimePlayerX", action: .syncAutoCrop),
        AppProfileRule(appName: "Spotify", bundleIdentifier: "com.spotify.client", action: .musicViz),
        AppProfileRule(appName: "Apple Music", bundleIdentifier: "com.apple.Music", action: .musicViz),
        AppProfileRule(appName: "Xcode", bundleIdentifier: "com.apple.dt.Xcode", action: .whiteLight),
        AppProfileRule(appName: "VS Code", bundleIdentifier: "com.microsoft.VSCode", action: .whiteLight)
    ]
}

public struct AppProfilesConfig: Codable, Equatable, Sendable {
    public var enabled: Bool = false
    public var rules: [AppProfileRule] = AppProfileRule.defaultRules

    public init() {}
}

/// Lightweight NSWorkspace observer that switches LumaSync modes automatically
/// when a matching app becomes active (zero polling, zero permissions!).
public final class AppProfileMonitor {
    public var onRuleMatched: ((AppProfileRule) -> Void)?

    private var observer: NSObjectProtocol?
    private var config = AppProfilesConfig()
    private var lastMatchedBundleID: String?

    public init() {}

    deinit {
        stop()
    }

    public func updateConfig(_ newConfig: AppProfilesConfig) {
        config = newConfig
        if config.enabled {
            startIfNeeded()
        } else {
            stop()
        }
    }

    private func startIfNeeded() {
        guard observer == nil else { return }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, self.config.enabled else { return }
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let bundleID = app.bundleIdentifier else {
                return
            }
            // Ignore LumaSync itself so opening our Settings/panel doesn't trigger a switch
            if bundleID == "com.lumasync.app" { return }
            guard bundleID != self.lastMatchedBundleID else { return }

            if let rule = self.config.rules.first(where: {
                $0.isEnabled && $0.bundleIdentifier.caseInsensitiveCompare(bundleID) == .orderedSame
            }) {
                self.lastMatchedBundleID = bundleID
                self.onRuleMatched?(rule)
            } else {
                self.lastMatchedBundleID = bundleID
            }
        }
    }

    public func stop() {
        if let obs = observer {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            observer = nil
        }
        lastMatchedBundleID = nil
    }
}
