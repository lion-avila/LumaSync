import Foundation
import Carbon.HIToolbox
import AppKit

public enum HotKeyAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case togglePower    = "Toggle Power"
    case toggleSync     = "Toggle Screen Sync"
    case toggleAudio    = "Toggle Music Visualizer"
    case brightnessUp   = "Brightness Up"
    case brightnessDown = "Brightness Down"

    public var id: String { rawValue }

    public var hotkeyID: UInt32 {
        switch self {
        case .togglePower:    return 1
        case .toggleSync:     return 2
        case .toggleAudio:    return 3
        case .brightnessUp:   return 4
        case .brightnessDown: return 5
        }
    }

    public var defaultBinding: HotKeyBinding {
        // Default: Control + Option + Command + key (works in any app, zero extra permissions!)
        let mods = UInt32(controlKey | optionKey | cmdKey)
        switch self {
        case .togglePower:    return HotKeyBinding(keyCode: UInt32(kVK_ANSI_L), modifiers: mods)
        case .toggleSync:     return HotKeyBinding(keyCode: UInt32(kVK_ANSI_S), modifiers: mods)
        case .toggleAudio:    return HotKeyBinding(keyCode: UInt32(kVK_ANSI_M), modifiers: mods)
        case .brightnessUp:   return HotKeyBinding(keyCode: UInt32(kVK_UpArrow), modifiers: mods)
        case .brightnessDown: return HotKeyBinding(keyCode: UInt32(kVK_DownArrow), modifiers: mods)
        }
    }
}

public struct HotKeyBinding: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32 // Carbon modifier mask (cmdKey, optionKey, controlKey, shiftKey)

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public var displayString: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0  { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0   { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0     { s += "⌘" }
        s += Self.keyCodeToString(keyCode)
        return s
    }

    public static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        if flags.contains(.option)  { mask |= UInt32(optionKey) }
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.shift)   { mask |= UInt32(shiftKey) }
        return mask
    }

    public static func keyCodeToString(_ code: UInt32) -> String {
        switch Int(code) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_Space: return "Space"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        default: return "Key\(code)"
        }
    }
}

public struct HotKeyConfig: Codable, Equatable, Sendable {
    public var enabled: Bool = true
    public var bindings: [String: HotKeyBinding] = {
        var map: [String: HotKeyBinding] = [:]
        for action in HotKeyAction.allCases {
            map[action.rawValue] = action.defaultBinding
        }
        return map
    }()

    public init() {}

    public func binding(for action: HotKeyAction) -> HotKeyBinding? {
        bindings[action.rawValue]
    }
}

/// Registers system-wide macOS global hotkeys using Carbon `RegisterEventHotKey`.
/// Works inside any app and full-screen games/movies with ZERO Accessibility permissions!
public final class GlobalHotKeyManager {
    public var onAction: ((HotKeyAction) -> Void)?

    private static let signature: OSType = 0x4C554D41 // 'LUMA'
    private var eventHandlerRef: EventHandlerRef?
    private var registeredRefs: [UInt32: EventHotKeyRef] = [:]

    public init() {
        installHandler()
    }

    deinit {
        unregisterAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData -> OSStatus in
            guard let event, let userData else { return noErr }
            var hkID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hkID
            )
            if err == noErr && hkID.signature == GlobalHotKeyManager.signature {
                let mgr = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                if let action = HotKeyAction.allCases.first(where: { $0.hotkeyID == hkID.id }) {
                    DispatchQueue.main.async {
                        mgr.onAction?(action)
                    }
                }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, selfPtr, &eventHandlerRef)
    }

    public func apply(_ config: HotKeyConfig) {
        unregisterAll()
        guard config.enabled else { return }

        for action in HotKeyAction.allCases {
            guard let binding = config.bindings[action.rawValue], binding.modifiers != 0 else { continue }
            var hotKeyRef: EventHotKeyRef?
            let hkID = EventHotKeyID(signature: Self.signature, id: action.hotkeyID)
            let status = RegisterEventHotKey(
                binding.keyCode,
                binding.modifiers,
                hkID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            if status == noErr, let ref = hotKeyRef {
                registeredRefs[action.hotkeyID] = ref
            }
        }
    }

    public func unregisterAll() {
        for (_, ref) in registeredRefs {
            UnregisterEventHotKey(ref)
        }
        registeredRefs.removeAll()
    }
}
