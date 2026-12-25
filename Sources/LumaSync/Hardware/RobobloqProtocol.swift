import Foundation

/// Exact wire-level protocol for Robobloq SyncLight / QuikLight USB HID LED controllers
/// (VendorID 0x1A86, ProductID 0xFE07, UsagePage 0xFF00).
public struct RobobloqDeviceInfo: Equatable, Sendable {
    public let modelID: String
    public let uuid: String
    public let displaySize: Int
    public let lampsAmount: Int
    public let firmwareVersion: String
}

public enum RobobloqAction: UInt8 {
    case setSyncScreen       = 128 // 0x80 ("SC" header)
    case writeDeviceInfo     = 129 // 0x81
    case readDeviceInfo      = 130 // 0x82
    case readDeviceUUID      = 131 // 0x83
    case setLedEffect        = 133 // 0x85
    case setSectionLED       = 134 // 0x86
    case setBrightness       = 135 // 0x87
    case setAutoOff          = 137 // 0x89
    case setDynamicSpeed     = 138 // 0x8A
    case setSoundSensitivity = 139 // 0x8B
    case setExternalAudio    = 145 // 0x91
    case setOpenUrl          = 147 // 0x93
    case setLampsAmount      = 149 // 0x95
    case setWhiteBright      = 150 // 0x96
    case turnOffLight        = 151 // 0x97
    case setComputerRhythm   = 152 // 0x98
}

public final class RobobloqProtocol {
    public static let vendorID: Int = 0x1A86   // 6790
    public static let productID: Int = 0xFE07  // 65031
    public static let usagePage: Int = 0xFF00  // Vendor-defined light control HID interface
    public static let hidPacketSize: Int = 64

    private var sequenceID: UInt8 = 1
    private let lock = NSLock()

    public init() {}

    public func nextSequenceID() -> UInt8 {
        lock.lock()
        defer { lock.unlock() }
        sequenceID = sequenceID &+ 1
        if sequenceID == 0 || sequenceID >= 255 {
            sequenceID = 1
        }
        return sequenceID
    }

    /// Standard Robobloq checksum: sum of all preceding bytes modulo 256.
    public static func checksum(_ bytes: [UInt8]) -> UInt8 {
        var sum: Int = 0
        for b in bytes {
            sum += Int(b)
        }
        return UInt8(sum & 0xFF)
    }

    private func buildRBPacket(action: RobobloqAction, payload: [UInt8] = []) -> [UInt8] {
        let totalLength = 6 + payload.count
        var buf: [UInt8] = [
            0x52, 0x42, // "RB"
            UInt8(totalLength & 0xFF),
            nextSequenceID(),
            action.rawValue
        ]
        buf.append(contentsOf: payload)
        buf.append(Self.checksum(buf))
        return buf
    }

    /// Query device ID, displaySize, LED count, UUID, and firmware version.
    public func readDeviceInfoPacket() -> [UInt8] {
        buildRBPacket(action: .readDeviceInfo)
    }

    /// Disables automatic URL popups from the controller button (matches SyncLight init handshake).
    public func setOpenUrlPacket(_ enabled: Bool) -> [UInt8] {
        buildRBPacket(action: .setOpenUrl, payload: [enabled ? 1 : 0])
    }

    /// Hardware power-off command.
    public func turnOffPacket() -> [UInt8] {
        buildRBPacket(action: .turnOffLight)
    }

    /// Hardware brightness command (clamped to firmware minimum 5...255).
    public func setBrightnessPacket(_ level: UInt8) -> [UInt8] {
        let clamped = max(UInt8(5), level)
        return buildRBPacket(action: .setBrightness, payload: [clamped])
    }

    /// Set a single solid RGB color across LEDs 1...lampsAmount (and black out trailing LEDs up to 254).
    public func setSolidColorPacket(r: UInt8, g: UInt8, b: UInt8, lampsAmount: Int) -> [UInt8] {
        let count = max(1, min(254, lampsAmount))
        var sections: [UInt8] = [1, r, g, b, UInt8(count)]
        if count < 254 {
            sections.append(contentsOf: [UInt8(count + 1), 0, 0, 0, 254])
        }
        return buildRBPacket(action: .setSectionLED, payload: sections)
    }

    /// Set per-LED or per-segment colors using the high-speed "SC" streaming protocol.
    /// Uses exact lossless run-length encoding (`mergeTolerance = 0` by default) so dark gradients
    /// and smoke never pop across segment boundaries.
    public func setPerLEDColorsPacket(_ leds: [(UInt8, UInt8, UInt8)], totalStripCap: Int = 254, mergeTolerance: Int = 0) -> [UInt8] {
        guard !leds.isEmpty else {
            return setSolidColorPacket(r: 0, g: 0, b: 0, lampsAmount: 65)
        }

        // Run-length encode adjacent similar RGB triples into [startLED, r, g, b, endLED]
        var sections: [UInt8] = []
        sections.reserveCapacity(leds.count * 5 + 5)

        var runStart = 1
        var cur = leds[0]
        let clampedCount = min(leds.count, 254)

        for i in 1..<clampedCount {
            let next = leds[i]
            let dr = abs(Int(next.0) - Int(cur.0))
            let dg = abs(Int(next.1) - Int(cur.1))
            let db = abs(Int(next.2) - Int(cur.2))
            if dr <= mergeTolerance && dg <= mergeTolerance && db <= mergeTolerance {
                continue
            } else {
                sections.append(UInt8(runStart))
                sections.append(cur.0)
                sections.append(cur.1)
                sections.append(cur.2)
                sections.append(UInt8(i)) // 1-based end index
                runStart = i + 1
                cur = next
            }
        }
        sections.append(UInt8(runStart))
        sections.append(cur.0)
        sections.append(cur.1)
        sections.append(cur.2)
        sections.append(UInt8(clampedCount))

        // Ensure any LEDs past lampsAmount stay dark
        if clampedCount < totalStripCap && totalStripCap <= 254 {
            sections.append(UInt8(clampedCount + 1))
            sections.append(0)
            sections.append(0)
            sections.append(0)
            sections.append(UInt8(totalStripCap))
        }

        let totalLength = 7 + sections.count
        var buf: [UInt8] = [
            0x53, 0x43, // "SC"
            UInt8((totalLength >> 8) & 0xFF),
            UInt8(totalLength & 0xFF),
            nextSequenceID(),
            RobobloqAction.setSyncScreen.rawValue
        ]
        buf.append(contentsOf: sections)
        buf.append(Self.checksum(buf))
        return buf
    }

    /// Optional firmware built-in dynamic effect command.
    public func setFirmwareEffectPacket(type: UInt8, index: UInt8) -> [UInt8] {
        buildRBPacket(action: .setLedEffect, payload: [type, index])
    }

    public func setDynamicSpeedPacket(_ speed: UInt8) -> [UInt8] {
        buildRBPacket(action: .setDynamicSpeed, payload: [min(100, speed)])
    }

    public func setLampsAmountPacket(_ count: UInt8) -> [UInt8] {
        buildRBPacket(action: .setLampsAmount, payload: [max(1, min(254, count))])
    }

    /// Splits a raw protocol packet into 64-byte HID output reports (zero-padded to 64 bytes).
    public static func chunkForHID(_ packet: [UInt8], reportSize: Int = hidPacketSize) -> [[UInt8]] {
        var chunks: [[UInt8]] = []
        var offset = 0
        while offset < packet.count {
            let end = min(offset + reportSize, packet.count)
            var chunk = Array(packet[offset..<end])
            if chunk.count < reportSize {
                chunk.append(contentsOf: repeatElement(UInt8(0), count: reportSize - chunk.count))
            }
            chunks.append(chunk)
            offset = end
        }
        return chunks
    }

    /// Parse response from `readDeviceInfo` ("RB" reply, >= 24 bytes).
    public static func parseDeviceInfo(_ bytes: [UInt8]) -> RobobloqDeviceInfo? {
        guard bytes.count >= 24,
              bytes[0] == 0x52, bytes[1] == 0x42 else {
            return nil
        }
        let idHex = bytes[5...7].map { String(format: "%02x", $0) }.joined()
        let displaySize = Int(bytes[8])
        let lamps = Int(bytes[11])
        let uuidHex = bytes[12...19].map { String(format: "%02x", $0) }.joined()
        let fw = "\(bytes[21]).\(bytes[22]).\(bytes[23])"
        return RobobloqDeviceInfo(
            modelID: idHex,
            uuid: uuidHex,
            displaySize: displaySize,
            lampsAmount: lamps > 0 ? lamps : 65,
            firmwareVersion: fw
        )
    }
}
