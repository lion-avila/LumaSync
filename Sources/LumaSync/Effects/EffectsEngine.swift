import Foundation
import SwiftUI

public enum AmbientEffect: String, Codable, CaseIterable, Identifiable, Sendable {
    case aurora       = "Aurora"
    case rainbowFlow  = "Rainbow Flow"
    case sunsetDrift  = "Sunset Drift"
    case fireplace    = "Fireplace"
    case deepOcean    = "Deep Ocean"
    case cyberpunk    = "Cyberpunk"
    case breathing    = "Breathing"
    case warmCandle   = "Warm Candle"
    case prismWave    = "Prism Wave"
    case nightFocus   = "Night Focus"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .aurora:      return "sparkles"
        case .rainbowFlow: return "rainbow"
        case .sunsetDrift: return "sun.horizon.fill"
        case .fireplace:   return "flame.fill"
        case .deepOcean:   return "water.waves"
        case .cyberpunk:   return "bolt.fill"
        case .breathing:   return "wind"
        case .warmCandle:  return "flame"
        case .prismWave:   return "waveform.path.ecg"
        case .nightFocus:  return "moon.stars.fill"
        }
    }

    public var previewColors: [Color] {
        switch self {
        case .aurora:      return [Color(hex: "#00F5A0"), Color(hex: "#00D9F5"), Color(hex: "#7B61FF")]
        case .rainbowFlow: return [.red, .orange, .yellow, .green, .cyan, .blue, .purple]
        case .sunsetDrift: return [Color(hex: "#FF5E62"), Color(hex: "#FF9966"), Color(hex: "#6B2CF5")]
        case .fireplace:   return [Color(hex: "#FF3B00"), Color(hex: "#FF7B00"), Color(hex: "#FFBA08")]
        case .deepOcean:   return [Color(hex: "#003B73"), Color(hex: "#0074B7"), Color(hex: "#38BDF8")]
        case .cyberpunk:   return [Color(hex: "#FF0080"), Color(hex: "#7928CA"), Color(hex: "#00DFD8")]
        case .breathing:   return [Color(hex: "#E2E8F0"), Color(hex: "#94A3B8"), Color(hex: "#475569")]
        case .warmCandle:  return [Color(hex: "#FFB347"), Color(hex: "#FF8C1A"), Color(hex: "#E65C00")]
        case .prismWave:   return [Color(hex: "#F43F5E"), Color(hex: "#38BDF8"), Color(hex: "#A855F7")]
        case .nightFocus:  return [Color(hex: "#FF9E44"), Color(hex: "#FF7B29"), Color(hex: "#D95D18")]
        }
    }
}

/// 30 FPS software effect renderer. Because every LED frame passes through ColorCalibration,
/// even animated scenes have accurate, natural colors instead of overly blue firmware presets.
public final class EffectsEngine {
    public var onLEDFrame: (([RGBColor]) -> Void)?

    private let timerQueue = DispatchQueue(label: "com.lumasync.effects", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private var phase: Double = 0
    private var effect: AmbientEffect = .aurora
    private var ledCount: Int = 65
    private var speed: Double = 0.5 // 0.1 ... 1.0
    private var accentColor: RGBColor = RGBColor(hex: "#FF9E44")

    public init() {}

    public func start(effect: AmbientEffect, ledCount: Int, speed: Double, accentColor: RGBColor) {
        timerQueue.async { [weak self] in
            guard let self else { return }
            self.effect = effect
            self.ledCount = max(1, ledCount)
            self.speed = speed
            self.accentColor = accentColor

            if self.timer == nil {
                let t = DispatchSource.makeTimerSource(queue: self.timerQueue)
                t.schedule(deadline: .now(), repeating: .milliseconds(33)) // ~30 FPS
                t.setEventHandler { [weak self] in
                    self?.tick()
                }
                self.timer = t
                t.resume()
            }
        }
    }

    public func update(effect: AmbientEffect, ledCount: Int, speed: Double, accentColor: RGBColor) {
        timerQueue.async { [weak self] in
            self?.effect = effect
            self?.ledCount = max(1, ledCount)
            self?.speed = speed
            self?.accentColor = accentColor
        }
    }

    public func stop() {
        timerQueue.async { [weak self] in
            self?.timer?.cancel()
            self?.timer = nil
        }
    }

    private func tick() {
        let rate = 0.012 + speed * 0.065
        phase += rate

        var frame = Array(repeating: RGBColor.black, count: ledCount)
        let denom = Double(max(1, ledCount - 1))

        for i in 0..<ledCount {
            let u = Double(i) / denom // 0...1 along strip
            frame[i] = renderPixel(u: u, t: phase, effect: effect)
        }

        onLEDFrame?(frame)
    }

    private func renderPixel(u: Double, t: Double, effect: AmbientEffect) -> RGBColor {
        switch effect {
        case .aurora:
            let w1 = 0.5 + 0.5 * sin(u * 5.0 + t * 1.1)
            let w2 = 0.5 + 0.5 * sin(u * 8.0 - t * 0.8 + 1.5)
            let c1 = RGBColor(r: 0.0, g: 0.96, b: 0.62)
            let c2 = RGBColor(r: 0.0, g: 0.72, b: 1.0)
            let c3 = RGBColor(r: 0.55, g: 0.25, b: 1.0)
            return c1.blended(with: c2, factor: w1).blended(with: c3, factor: w2 * 0.65)

        case .rainbowFlow:
            let hue = (u + t * 0.14).truncatingRemainder(dividingBy: 1.0)
            return RGBColor(hue: hue, saturation: 0.95, brightness: 1.0)

        case .sunsetDrift:
            let w = 0.5 + 0.5 * sin(u * 4.0 + t * 0.7)
            let w2 = 0.5 + 0.5 * cos(u * 2.5 - t * 0.45)
            let warm = RGBColor(r: 1.0, g: 0.34, b: 0.12)
            let gold = RGBColor(r: 1.0, g: 0.64, b: 0.20)
            let dusk = RGBColor(r: 0.55, g: 0.18, b: 0.78)
            return warm.blended(with: gold, factor: w).blended(with: dusk, factor: w2 * 0.45)

        case .fireplace:
            let f1 = 0.5 + 0.5 * sin(u * 13.0 + t * 2.8)
            let f2 = 0.5 + 0.5 * sin(u * 23.0 - t * 4.1 + 0.7)
            let flicker = 0.55 + 0.45 * (f1 * 0.6 + f2 * 0.4)
            let ember = RGBColor(r: 1.0, g: 0.16, b: 0.0)
            let flame = RGBColor(r: 1.0, g: 0.56, b: 0.04)
            let base = ember.blended(with: flame, factor: f1)
            return RGBColor(r: base.r * flicker, g: base.g * flicker, b: base.b * flicker)

        case .deepOcean:
            let wave = 0.5 + 0.5 * sin(u * 6.0 + t * 0.9)
            let shimmer = 0.5 + 0.5 * sin(u * 14.0 - t * 1.4)
            let deep = RGBColor(r: 0.0, g: 0.18, b: 0.55)
            let mid = RGBColor(r: 0.0, g: 0.58, b: 0.85)
            let foam = RGBColor(r: 0.25, g: 0.92, b: 0.95)
            return deep.blended(with: mid, factor: wave).blended(with: foam, factor: pow(shimmer, 3) * 0.55)

        case .cyberpunk:
            let w = 0.5 + 0.5 * sin(u * 6.28 + t * 1.5)
            let pulse = 0.5 + 0.5 * cos(u * 12.0 - t * 2.1)
            let magenta = RGBColor(r: 1.0, g: 0.0, b: 0.55)
            let cyan = RGBColor(r: 0.0, g: 0.90, b: 1.0)
            let violet = RGBColor(r: 0.48, g: 0.12, b: 0.95)
            return magenta.blended(with: cyan, factor: w).blended(with: violet, factor: pulse * 0.35)

        case .breathing:
            let breath = 0.18 + 0.82 * pow(0.5 + 0.5 * sin(t * 0.9), 1.6)
            return RGBColor(r: accentColor.r * breath, g: accentColor.g * breath, b: accentColor.b * breath)

        case .warmCandle:
            let sway = 0.78 + 0.22 * sin(t * 2.3 + sin(u * 5.0) * 1.8) * cos(t * 1.7 + u * 3.0)
            let c = RGBColor.fromKelvin(2200 + sway * 450)
            return RGBColor(r: c.r * sway, g: c.g * sway, b: c.b * sway)

        case .prismWave:
            let wave = 0.5 + 0.5 * sin(u * 9.0 - t * 1.8)
            let hue = (u * 0.65 + t * 0.08 + wave * 0.12).truncatingRemainder(dividingBy: 1.0)
            let br = 0.45 + 0.55 * wave
            return RGBColor(hue: hue, saturation: 0.88, brightness: br)

        case .nightFocus:
            let drift = 0.85 + 0.15 * sin(u * 3.14 + t * 0.35)
            let warm = RGBColor.fromKelvin(2700)
            return RGBColor(r: warm.r * drift, g: warm.g * drift, b: warm.b * drift)
        }
    }
}

private extension Color {
    init(hex: String) {
        let rgb = RGBColor(hex: hex)
        self.init(red: rgb.r, green: rgb.g, blue: rgb.b)
    }
}
