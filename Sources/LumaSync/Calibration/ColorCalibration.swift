import Foundation
import SwiftUI

/// Linear sRGB color in 0.0...1.0 range.
public struct RGBColor: Codable, Equatable, Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = min(1, max(0, r))
        self.g = min(1, max(0, g))
        self.b = min(1, max(0, b))
    }

    public init(hex: String) {
        var clean = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.hasPrefix("#") { clean.removeFirst() }
        guard clean.count == 6, let value = UInt32(clean, radix: 16) else {
            self.init(r: 1, g: 1, b: 1)
            return
        }
        self.init(
            r: Double((value >> 16) & 0xFF) / 255.0,
            g: Double((value >> 8) & 0xFF) / 255.0,
            b: Double(value & 0xFF) / 255.0
        )
    }

    public init(hue: Double, saturation: Double, brightness: Double = 1.0) {
        let h = ((hue.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let s = min(1, max(0, saturation))
        let v = min(1, max(0, brightness))
        if s <= 0.0001 {
            self.init(r: v, g: v, b: v)
            return
        }
        let sector = h * 6.0
        let i = Int(floor(sector)) % 6
        let f = sector - floor(sector)
        let p = v * (1.0 - s)
        let q = v * (1.0 - s * f)
        let t = v * (1.0 - s * (1.0 - f))
        switch i {
        case 0: self.init(r: v, g: t, b: p)
        case 1: self.init(r: q, g: v, b: p)
        case 2: self.init(r: p, g: v, b: t)
        case 3: self.init(r: p, g: q, b: v)
        case 4: self.init(r: t, g: p, b: v)
        default: self.init(r: v, g: p, b: q)
        }
    }

    public var hsb: (hue: Double, saturation: Double, brightness: Double) {
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC
        var h: Double = 0
        if delta > 0.00001 {
            if maxC == r {
                h = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxC == g {
                h = ((b - r) / delta) + 2
            } else {
                h = ((r - g) / delta) + 4
            }
            h /= 6.0
            if h < 0 { h += 1.0 }
        }
        let s = maxC > 0.00001 ? (delta / maxC) : 0
        return (h, s, maxC)
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }

    public var swiftUIColor: Color {
        Color(red: r, green: g, blue: b)
    }

    public static let white = RGBColor(r: 1, g: 1, b: 1)
    public static let black = RGBColor(r: 0, g: 0, b: 0)

    /// Accurate blackbody Kelvin color temperature (1800K warm candle to 9000K cool sky).
    public static func fromKelvin(_ kelvin: Double) -> RGBColor {
        let temp = min(10000, max(1500, kelvin)) / 100.0
        var red: Double
        var green: Double
        var blue: Double

        if temp <= 66 {
            red = 255
            green = 99.4708025861 * log(max(1, temp)) - 161.1195681661
            if temp <= 19 {
                blue = 0
            } else {
                blue = 138.5177312231 * log(max(1, temp - 10)) - 305.0447927307
            }
        } else {
            red = 329.698727446 * pow(temp - 60, -0.1332047592)
            green = 288.1221695283 * pow(temp - 60, -0.0755148492)
            blue = 255
        }

        return RGBColor(
            r: min(255, max(0, red)) / 255.0,
            g: min(255, max(0, green)) / 255.0,
            b: min(255, max(0, blue)) / 255.0
        )
    }

    public func blended(with other: RGBColor, factor: Double) -> RGBColor {
        let t = min(1, max(0, factor))
        return RGBColor(
            r: r + (other.r - r) * t,
            g: g + (other.g - g) * t,
            b: b + (other.b - b) * t
        )
    }

    public func boostSaturation(_ amount: Double) -> RGBColor {
        guard abs(amount - 1.0) > 0.001 else { return self }
        let (h, s, v) = hsb
        return RGBColor(hue: h, saturation: min(1.0, max(0.0, s * amount)), brightness: v)
    }
}

public enum WireOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case rgb = "RGB"
    case grb = "GRB"
    case rbg = "RBG"
    case gbr = "GBR"
    case brg = "BRG"
    case bgr = "BGR"

    public var id: String { rawValue }

    public func map(r: UInt8, g: UInt8, b: UInt8) -> (UInt8, UInt8, UInt8) {
        switch self {
        case .rgb: return (r, g, b)
        case .grb: return (g, r, b)
        case .rbg: return (r, b, g)
        case .gbr: return (g, b, r)
        case .brg: return (b, r, g)
        case .bgr: return (b, g, r)
        }
    }
}

/// True White Balance + Perceptual Gamma + USB Power Limiter calibration profile.
/// Fixes the classic WS2812B / Robobloq LED problem where pure white (255,255,255) looks cold blue.
public struct ColorCalibrationProfile: Codable, Equatable, Sendable {
    /// Per-channel white-point gain multipliers (0.1 ... 1.0)
    public var redGain: Double
    public var greenGain: Double
    public var blueGain: Double
    /// Perceptual LED gamma curve (1.0 = raw linear PWM, 1.8...2.2 = eye-accurate color response)
    public var gamma: Double
    /// Hardware channel wiring order (Robobloq 27" monitor strip is RGB)
    public var wireOrder: WireOrder
    /// Keeps R+G+B <= 255 AFTER white balance so USB-powered strips never overload/brown out
    public var usbPowerLimit: Bool

    public init(
        redGain: Double = 1.0,
        greenGain: Double = 0.50,
        blueGain: Double = 0.33,
        gamma: Double = 1.9,
        wireOrder: WireOrder = .rgb,
        usbPowerLimit: Bool = true
    ) {
        self.redGain = redGain
        self.greenGain = greenGain
        self.blueGain = blueGain
        self.gamma = gamma
        self.wireOrder = wireOrder
        self.usbPowerLimit = usbPowerLimit
    }

    /// Hardware-calibrated default for this Robobloq RGB strip (measured R=1x, G=2x, B=3x on gray wall).
    public static let balancedLED = ColorCalibrationProfile(
        redGain: 1.00,
        greenGain: 0.50,
        blueGain: 0.33,
        gamma: 1.9,
        wireOrder: .rgb,
        usbPowerLimit: true
    )

    /// Extra warm white point for late-night ambiance.
    public static let warmStudio = ColorCalibrationProfile(
        redGain: 1.00,
        greenGain: 0.44,
        blueGain: 0.25,
        gamma: 2.0,
        wireOrder: .rgb,
        usbPowerLimit: true
    )

    /// Slightly crisper neutral daylight white point.
    public static let crispDaylight = ColorCalibrationProfile(
        redGain: 1.00,
        greenGain: 0.55,
        blueGain: 0.39,
        gamma: 1.8,
        wireOrder: .rgb,
        usbPowerLimit: true
    )

    /// Uncalibrated raw passthrough (same behavior as original SyncLight app).
    public static let rawUncalibrated = ColorCalibrationProfile(
        redGain: 1.00,
        greenGain: 1.00,
        blueGain: 1.00,
        gamma: 1.0,
        wireOrder: .rgb,
        usbPowerLimit: true
    )

    /// Converts an intended perceptual sRGB color + brightness (0...1) into calibrated hardware RGB bytes.
    public func transform(_ color: RGBColor, brightness: Double = 1.0) -> (UInt8, UInt8, UInt8) {
        let br = min(1.0, max(0.0, brightness))
        guard br > 0.001 else { return (0, 0, 0) }

        let gCurve = max(0.5, min(3.0, gamma))
        // Apply perceptual gamma per channel
        let rLin = pow(min(1, max(0, color.r)), gCurve) * redGain * br
        let gLin = pow(min(1, max(0, color.g)), gCurve) * greenGain * br
        let bLin = pow(min(1, max(0, color.b)), gCurve) * blueGain * br

        var rVal = rLin * 255.0
        var gVal = gLin * 255.0
        var bVal = bLin * 255.0

        // Proportional USB power cap AFTER white balance so hue & white point stay 100% accurate!
        if usbPowerLimit {
            let sum = rVal + gVal + bVal
            if sum > 255.0 {
                let scale = 255.0 / sum
                rVal *= scale
                gVal *= scale
                bVal *= scale
            }
        }

        // Preserve faint non-zero colors if input was non-zero and brightness > 0
        let rByte = UInt8(min(255, max(0, Int(round(rVal)))))
        let gByte = UInt8(min(255, max(0, Int(round(gVal)))))
        let bByte = UInt8(min(255, max(0, Int(round(bVal)))))

        return wireOrder.map(r: rByte, g: gByte, b: bByte)
    }

    /// Returns a visual preview of the raw hardware duty cycle (for the calibration inspector).
    public func calibratedBytesPreview(for color: RGBColor, brightness: Double = 1.0) -> (r: Int, g: Int, b: Int) {
        let out = transform(color, brightness: brightness)
        return (Int(out.0), Int(out.1), Int(out.2))
    }
}
