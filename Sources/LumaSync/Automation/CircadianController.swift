import Foundation

public struct CircadianConfig: Codable, Equatable, Sendable {
    public var enabled: Bool = false
    public var dayKelvin: Double = 5500      // Crisp daytime neutral white
    public var nightKelvin: Double = 2700    // Warm amber night glow
    public var sunriseHour: Double = 7.0     // 07:00
    public var sunsetHour: Double = 18.5     // 18:30 (ramps smoothly over 2.5 hours)
    public var transitionHours: Double = 2.5
    public var dimAtNight: Bool = false
    public var nightBrightness: Double = 0.60

    public init() {}

    /// Computes smooth interpolated Kelvin & optional target brightness for the current time of day.
    public func evaluate(date: Date = Date()) -> (kelvin: Double, phaseName: String, warmFactor: Double) {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0

        let morningEnd = sunriseHour + min(1.5, transitionHours)
        let eveningEnd = sunsetHour + transitionHours

        let warmFactor: Double
        let phase: String

        if hour >= morningEnd && hour < sunsetHour {
            // Daytime
            warmFactor = 0.0
            phase = "Daytime"
        } else if hour >= sunsetHour && hour < eveningEnd {
            // Smooth Sunset Ramp (0 -> 1)
            let t = (hour - sunsetHour) / max(0.25, transitionHours)
            warmFactor = t * t * (3.0 - 2.0 * t) // Smoothstep
            phase = "Sunset Shift"
        } else if hour >= sunriseHour && hour < morningEnd {
            // Smooth Sunrise Ramp (1 -> 0)
            let t = (hour - sunriseHour) / max(0.25, morningEnd - sunriseHour)
            warmFactor = 1.0 - (t * t * (3.0 - 2.0 * t))
            phase = "Sunrise Shift"
        } else {
            // Nighttime
            warmFactor = 1.0
            phase = "Nighttime"
        }

        let k = dayKelvin + (nightKelvin - dayKelvin) * warmFactor
        return (round(k), phase, warmFactor)
    }
}

/// Periodic scheduler that gently shifts your desk backlight's color temperature from
/// crisp daytime white to warm evening amber — like macOS Night Shift for your wall.
public final class CircadianController {
    public var onApply: ((_ kelvin: Double, _ targetBrightness: Double?) -> Void)?

    private var timer: Timer?
    private var config = CircadianConfig()

    public init() {}

    deinit {
        stop()
    }

    public func updateConfig(_ newConfig: CircadianConfig, applyImmediately: Bool = true) {
        config = newConfig
        if config.enabled {
            startIfNeeded()
            if applyImmediately {
                tick()
            }
        } else {
            stop()
        }
    }

    private func startIfNeeded() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    public func tick() {
        guard config.enabled else { return }
        let eval = config.evaluate()
        let nightBr: Double? = (config.dimAtNight && eval.warmFactor > 0.5) ? config.nightBrightness : nil
        onApply?(eval.kelvin, nightBr)
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }
}
