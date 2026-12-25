import Foundation
import ScreenCaptureKit
import CoreVideo
import CoreGraphics

public enum StripDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Bottom-Right -> Top-Right -> Top-Left -> Bottom-Left (matches SyncLight installationMethod = 1)
    case counterClockwise = "Counter-Clockwise"
    /// Bottom-Left -> Top-Left -> Top-Right -> Bottom-Right (matches SyncLight installationMethod = 0)
    case clockwise = "Clockwise"

    public var id: String { rawValue }
}

public enum SyncSamplingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case ambientEdge = "Ambient Edge"
    case cinemaCrop  = "Auto Crop"
    case averageGlow = "Full Average"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if raw == "Cinema (Auto-Crop)" || raw == "Auto Crop" {
            self = .cinemaCrop
        } else {
            self = SyncSamplingMode(rawValue: raw) ?? .ambientEdge
        }
    }
}

public struct StripLayoutConfig: Codable, Equatable, Sendable {
    public var ledCount: Int = 65
    public var edgeCount: Int = 3 // 3 (Left/Top/Right) or 4 (Left/Top/Right/Bottom)
    public var direction: StripDirection = .counterClockwise // Matches user's config (installationMethod: 1)

    public init(ledCount: Int = 65, edgeCount: Int = 3, direction: StripDirection = .counterClockwise) {
        self.ledCount = ledCount
        self.edgeCount = edgeCount
        self.direction = direction
    }

    /// Computes LED counts along each edge for a 16:9 monitor aspect ratio.
    public func edgeBreakdown(aspectRatio: Double = 16.0 / 9.0) -> (left: Int, top: Int, right: Int, bottom: Int) {
        let total = max(12, min(254, ledCount))
        if edgeCount == 4 {
            // 2*H + 2*V = total, H / V = aspectRatio
            let v = max(3, Int(round(Double(total) / (2.0 * (aspectRatio + 1.0)))))
            let h = max(4, (total - 2 * v) / 2)
            let rem = total - (2 * v + 2 * h)
            return (left: v, top: h + rem, right: v, bottom: h)
        } else {
            // 3 edges: Left + Top + Right, H / V = aspectRatio
            // total = H + 2*V => V = total / (aspectRatio + 2)
            let v = max(3, Int(round(Double(total) / (aspectRatio + 2.0))))
            let h = max(4, total - 2 * v)
            return (left: v, top: h, right: v, bottom: 0)
        }
    }
}

public struct DisplayOption: Identifiable, Equatable, Hashable {
    public let id: CGDirectDisplayID
    public let name: String
    public let width: Int
    public let height: Int
    public let isMain: Bool
}

public struct SyncParameters: Codable, Equatable, Sendable {
    public var mode: SyncSamplingMode = .ambientEdge
    public var smoothing: Double = 0.35        // 0.0 (instant) ... 0.90 (ultra-smooth)
    public var edgeBlur: Double? = 0.65        // Spatial blur across neighboring LEDs (eliminates edge flicker)
    public var brightnessBoost: Double? = 1.55 // Compensates for averaged video luminance + gamma curve (1.0x ... 2.5x)
    public var saturationBoost: Double = 1.25  // 0.8 ... 2.0
    public var captureDepth: Double = 0.18     // 0.06 ... 0.35 of screen width/height
    public var ambientFloor: Double = 0.03     // 0.0 ... 0.20 minimum glow in dark scenes
    public var targetFPS: Int = 60             // 30 or 60 (default 60 for lowest latency)

    public var resolvedEdgeBlur: Double {
        edgeBlur ?? 0.65
    }

    public var resolvedBrightnessBoost: Double {
        brightnessBoost ?? 1.55
    }
}

/// Native macOS ScreenCaptureKit ambient lighting engine.
/// Captures downscaled 64×36 BGRA frames directly on the GPU for sub-1% CPU usage.
public final class ScreenSyncEngine: NSObject, SCStreamOutput, SCStreamDelegate {
    public var onLEDFrame: (([RGBColor]) -> Void)?
    public var onFPSUpdate: ((Double) -> Void)?
    public var onError: ((String) -> Void)?

    private let sampleQueue = DispatchQueue(label: "com.lumasync.screencapture", qos: .userInteractive)
    private let stateLock = NSLock()

    private var stream: SCStream?
    private var isActive: Bool = false
    private var previousColors: [RGBColor] = []
    private var layout: StripLayoutConfig = StripLayoutConfig()
    private var params: SyncParameters = SyncParameters()
    private var frameCounter: Int = 0
    private var lastFPSCheck: CFTimeInterval = CACurrentMediaTime()

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return stream != nil
    }

    public func updateConfig(layout: StripLayoutConfig, params: SyncParameters) {
        stateLock.lock()
        self.layout = layout
        self.params = params
        if self.previousColors.count != layout.ledCount {
            self.previousColors = Array(repeating: .black, count: layout.ledCount)
        }
        stateLock.unlock()
    }

    public static func hasScreenRecordingPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    public static func requestScreenRecordingPermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    public func fetchDisplays() async -> [DisplayOption] {
        // NEVER trigger SCShareableContent unless Screen Recording is already granted;
        // use permission-free CoreGraphics display enumeration otherwise!
        if !Self.hasScreenRecordingPermission() {
            var count: UInt32 = 0
            CGGetActiveDisplayList(0, nil, &count)
            guard count > 0 else { return [] }
            var ids = Array<CGDirectDisplayID>(repeating: 0, count: Int(count))
            CGGetActiveDisplayList(count, &ids, &count)
            let mainID = CGMainDisplayID()
            return ids.enumerated().map { idx, id in
                let w = CGDisplayPixelsWide(id)
                let h = CGDisplayPixelsHigh(id)
                let isMain = id == mainID
                let title = isMain ? "Display \(idx + 1) (Main · \(w)×\(h))"
                                   : "Display \(idx + 1) (\(w)×\(h))"
                return DisplayOption(id: id, name: title, width: w, height: h, isMain: isMain)
            }
        }

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            let mainID = CGMainDisplayID()
            return content.displays.enumerated().map { idx, disp in
                let isMain = disp.displayID == mainID
                let title = isMain ? "Display \(idx + 1) (Main · \(disp.width)×\(disp.height))"
                                   : "Display \(idx + 1) (\(disp.width)×\(disp.height))"
                return DisplayOption(
                    id: disp.displayID,
                    name: title,
                    width: disp.width,
                    height: disp.height,
                    isMain: isMain
                )
            }
        } catch {
            return []
        }
    }

    /// Synchronously prevents any trailing capture callbacks from emitting frames after Stop.
    public func cancelOutputImmediately() {
        stateLock.withLock {
            isActive = false
        }
    }

    public func start(displayID: CGDirectDisplayID?, layout: StripLayoutConfig, params: SyncParameters) async throws {
        await stop()

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard !content.displays.isEmpty else {
            throw NSError(domain: "LumaSync", code: 1, userInfo: [NSLocalizedDescriptionKey: "No displays found."])
        }

        let targetDisplay: SCDisplay
        if let wanted = displayID, let found = content.displays.first(where: { $0.displayID == wanted }) {
            targetDisplay = found
        } else {
            targetDisplay = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) ?? content.displays[0]
        }

        stateLock.withLock {
            self.isActive = true
            self.layout = layout
            self.params = params
            self.previousColors = Array(repeating: .black, count: layout.ledCount)
            self.frameCounter = 0
            self.lastFPSCheck = CACurrentMediaTime()
        }

        let filter = SCContentFilter(display: targetDisplay, excludingWindows: [])
        let config = SCStreamConfiguration()
        // Even-aligned 64×36 GPU texture + double-buffered queueDepth = 2 (required by Apple Silicon IOSurface)
        config.width = 64
        config.height = 36
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.showsCursor = false
        config.capturesAudio = false
        config.queueDepth = 2
        let fps = max(15, min(60, params.targetFPS))
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))

        let newStream = SCStream(filter: filter, configuration: config, delegate: self)
        try newStream.addStreamOutput(self, type: .screen, sampleHandlerQueue: sampleQueue)
        try await newStream.startCapture()

        stateLock.withLock {
            self.stream = newStream
        }
    }

    public func stop() async {
        let active: SCStream? = stateLock.withLock {
            isActive = false
            let s = stream
            stream = nil
            return s
        }

        if let active {
            try? await active.stopCapture()
        }
    }

    // MARK: - SCStreamDelegate

    public func stream(_ stream: SCStream, didStopWithError error: Error) {
        stateLock.lock()
        if self.stream === stream {
            self.stream = nil
        }
        stateLock.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.onError?(error.localizedDescription)
        }
    }

    // MARK: - SCStreamOutput

    public func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              CMSampleBufferIsValid(sampleBuffer),
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width >= 8, height >= 8 else { return }

        let (active, curLayout, curParams, prevIn): (Bool, StripLayoutConfig, SyncParameters, [RGBColor]) = stateLock.withLock {
            (self.isActive, self.layout, self.params, self.previousColors)
        }
        guard active else { return }
        var prev = prevIn

        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        var sampled = sampleLEDs(
            ptr: ptr,
            width: width,
            height: height,
            bytesPerRow: bytesPerRow,
            layout: curLayout,
            params: curParams
        )

        // Spatial Gaussian blur along the LED strip so small edge artifacts / smoke glide smoothly
        let blurStrength = curParams.resolvedEdgeBlur
        if blurStrength > 0.02 && sampled.count >= 3 && curParams.mode != .averageGlow {
            sampled = spatialBlurLEDs(sampled, strength: blurStrength, wrapAround: curLayout.edgeCount == 4)
        }

        // Adaptive temporal smoothing + hysteresis deadband:
        //   • Ignores tiny video-compression micro-jitter (<2% delta) so dark smoke stays rock-steady
        //   • Small/medium motion glides smoothly without stepping
        //   • True scene cuts & big flashes (>35% jump) snap responsively
        let baseAlpha = 1.0 - min(0.92, max(0.0, curParams.smoothing))
        let deadband = 0.012 + curParams.smoothing * 0.020
        if prev.count != sampled.count {
            prev = sampled
        } else {
            for i in 0..<sampled.count {
                let p = prev[i]
                let s = sampled[i]
                let delta = max(abs(s.r - p.r), abs(s.g - p.g), abs(s.b - p.b))
                if delta < deadband {
                    // Hold steady to eliminate dark video compression shimmer
                    continue
                }
                let boost = delta > 0.35 ? min(0.85, (delta - 0.35) * 2.0) : 0.0
                let effectiveAlpha = min(1.0, baseAlpha + (1.0 - baseAlpha) * boost)
                prev[i] = p.blended(with: s, factor: effectiveAlpha)
            }
        }

        stateLock.lock()
        self.previousColors = prev
        self.frameCounter += 1
        let now = CACurrentMediaTime()
        let elapsed = now - self.lastFPSCheck
        var reportFPS: Double? = nil
        if elapsed >= 1.0 {
            reportFPS = Double(self.frameCounter) / elapsed
            self.frameCounter = 0
            self.lastFPSCheck = now
        }
        stateLock.unlock()

        onLEDFrame?(prev)
        if let fps = reportFPS {
            DispatchQueue.main.async { [weak self] in
                self?.onFPSUpdate?(fps)
            }
        }
    }

    private func sampleLEDs(
        ptr: UnsafePointer<UInt8>,
        width: Int,
        height: Int,
        bytesPerRow: Int,
        layout: StripLayoutConfig,
        params: SyncParameters
    ) -> [RGBColor] {
        // Optional Cinema Mode black-bar crop detection (letterbox / pillarbox)
        var topInset = 0
        var bottomInset = 0
        var leftInset = 0
        var rightInset = 0

        if params.mode == .cinemaCrop {
            let maxYCrop = height / 4
            let maxXCrop = width / 5
            while topInset < maxYCrop && rowIsDark(ptr: ptr, y: topInset, width: width, bytesPerRow: bytesPerRow) {
                topInset += 1
            }
            while bottomInset < maxYCrop && rowIsDark(ptr: ptr, y: height - 1 - bottomInset, width: width, bytesPerRow: bytesPerRow) {
                bottomInset += 1
            }
            while leftInset < maxXCrop && colIsDark(ptr: ptr, x: leftInset, height: height, bytesPerRow: bytesPerRow) {
                leftInset += 1
            }
            while rightInset < maxXCrop && colIsDark(ptr: ptr, x: width - 1 - rightInset, height: height, bytesPerRow: bytesPerRow) {
                rightInset += 1
            }
        }

        let activeLeft = leftInset
        let activeRight = max(activeLeft + 4, width - rightInset)
        let activeTop = topInset
        let activeBottom = max(activeTop + 4, height - bottomInset)
        let activeW = activeRight - activeLeft
        let activeH = activeBottom - activeTop

        if params.mode == .averageGlow {
            let avg = postProcess(
                averageRect(ptr: ptr, x0: activeLeft, y0: activeTop, x1: activeRight, y1: activeBottom, bytesPerRow: bytesPerRow),
                params: params
            )
            return Array(repeating: avg, count: layout.ledCount)
        }

        let depthX = max(2, Int(round(Double(activeW) * params.captureDepth)))
        let depthY = max(2, Int(round(Double(activeH) * params.captureDepth)))

        let breakdown = layout.edgeBreakdown(aspectRatio: Double(width) / Double(height))

        // Sample edges with overlapping soft windows so small objects don't jump harshly between adjacent LEDs
        let overlapY = max(1, activeH / max(1, breakdown.left * 2))
        let overlapX = max(1, activeW / max(1, breakdown.top * 2))

        // Left (bottom -> top)
        var leftColors: [RGBColor] = []
        leftColors.reserveCapacity(breakdown.left)
        for i in 0..<breakdown.left {
            let t0 = 1.0 - Double(i + 1) / Double(breakdown.left)
            let t1 = 1.0 - Double(i) / Double(breakdown.left)
            let y0 = max(activeTop, activeTop + Int(floor(t0 * Double(activeH))) - overlapY)
            let y1 = min(activeBottom, max(y0 + 1, activeTop + Int(ceil(t1 * Double(activeH))) + overlapY))
            let c = averageRect(ptr: ptr, x0: activeLeft, y0: y0, x1: min(activeRight, activeLeft + depthX), y1: y1, bytesPerRow: bytesPerRow)
            leftColors.append(postProcess(c, params: params))
        }

        // Top (left -> right)
        var topColors: [RGBColor] = []
        topColors.reserveCapacity(breakdown.top)
        for i in 0..<breakdown.top {
            let t0 = Double(i) / Double(breakdown.top)
            let t1 = Double(i + 1) / Double(breakdown.top)
            let x0 = max(activeLeft, activeLeft + Int(floor(t0 * Double(activeW))) - overlapX)
            let x1 = min(activeRight, max(x0 + 1, activeLeft + Int(ceil(t1 * Double(activeW))) + overlapX))
            let c = averageRect(ptr: ptr, x0: x0, y0: activeTop, x1: x1, y1: min(activeBottom, activeTop + depthY), bytesPerRow: bytesPerRow)
            topColors.append(postProcess(c, params: params))
        }

        // Right (top -> bottom)
        var rightColors: [RGBColor] = []
        rightColors.reserveCapacity(breakdown.right)
        for i in 0..<breakdown.right {
            let t0 = Double(i) / Double(breakdown.right)
            let t1 = Double(i + 1) / Double(breakdown.right)
            let y0 = max(activeTop, activeTop + Int(floor(t0 * Double(activeH))) - overlapY)
            let y1 = min(activeBottom, max(y0 + 1, activeTop + Int(ceil(t1 * Double(activeH))) + overlapY))
            let c = averageRect(ptr: ptr, x0: max(activeLeft, activeRight - depthX), y0: y0, x1: activeRight, y1: y1, bytesPerRow: bytesPerRow)
            rightColors.append(postProcess(c, params: params))
        }

        // Bottom (right -> left) if 4-edge
        var bottomColors: [RGBColor] = []
        if breakdown.bottom > 0 {
            bottomColors.reserveCapacity(breakdown.bottom)
            for i in 0..<breakdown.bottom {
                let t0 = 1.0 - Double(i + 1) / Double(breakdown.bottom)
                let t1 = 1.0 - Double(i) / Double(breakdown.bottom)
                let x0 = activeLeft + Int(floor(t0 * Double(activeW)))
                let x1 = max(x0 + 1, activeLeft + Int(ceil(t1 * Double(activeW))))
                let c = averageRect(ptr: ptr, x0: x0, y0: max(activeTop, activeBottom - depthY), x1: min(activeRight, x1), y1: activeBottom, bytesPerRow: bytesPerRow)
                bottomColors.append(postProcess(c, params: params))
            }
        }

        // Assemble in physical strip direction
        var ordered: [RGBColor] = []
        ordered.reserveCapacity(layout.ledCount)

        switch layout.direction {
        case .clockwise:
            ordered.append(contentsOf: leftColors)
            ordered.append(contentsOf: topColors)
            ordered.append(contentsOf: rightColors)
            if breakdown.bottom > 0 { ordered.append(contentsOf: bottomColors) }
        case .counterClockwise:
            // Bottom-Right -> Top-Right -> Top-Left -> Bottom-Left (matches Robobloq installationMethod = 1)
            ordered.append(contentsOf: rightColors.reversed())
            ordered.append(contentsOf: topColors.reversed())
            ordered.append(contentsOf: leftColors.reversed())
            if breakdown.bottom > 0 { ordered.append(contentsOf: bottomColors.reversed()) }
        }

        return ordered
    }

    private func averageRect(
        ptr: UnsafePointer<UInt8>,
        x0: Int, y0: Int, x1: Int, y1: Int,
        bytesPerRow: Int
    ) -> RGBColor {
        var rSum: Double = 0
        var gSum: Double = 0
        var bSum: Double = 0
        var count: Double = 0

        for y in y0..<y1 {
            let row = ptr.advanced(by: y * bytesPerRow)
            for x in x0..<x1 {
                let px = row.advanced(by: x * 4)
                // BGRA pixel order
                bSum += Double(px[0])
                gSum += Double(px[1])
                rSum += Double(px[2])
                count += 1
            }
        }

        guard count > 0 else { return .black }
        return RGBColor(
            r: (rSum / count) / 255.0,
            g: (gSum / count) / 255.0,
            b: (bSum / count) / 255.0
        )
    }

    private func rowIsDark(ptr: UnsafePointer<UInt8>, y: Int, width: Int, bytesPerRow: Int) -> Bool {
        let row = ptr.advanced(by: y * bytesPerRow)
        var maxVal: UInt8 = 0
        for x in stride(from: 2, to: width - 2, by: 2) {
            let px = row.advanced(by: x * 4)
            maxVal = max(maxVal, px[0], px[1], px[2])
            if maxVal > 18 { return false }
        }
        return true
    }

    private func colIsDark(ptr: UnsafePointer<UInt8>, x: Int, height: Int, bytesPerRow: Int) -> Bool {
        var maxVal: UInt8 = 0
        for y in stride(from: 2, to: height - 2, by: 2) {
            let px = ptr.advanced(by: y * bytesPerRow + x * 4)
            maxVal = max(maxVal, px[0], px[1], px[2])
            if maxVal > 18 { return false }
        }
        return true
    }

    /// Multi-pass 1D Gaussian spatial blur along the LED strip so edge artifacts & smoke diffuse cleanly.
    private func spatialBlurLEDs(_ leds: [RGBColor], strength: Double, wrapAround: Bool) -> [RGBColor] {
        let n = leds.count
        guard n >= 3 else { return leds }
        // 1..5 passes depending on strength (0.0 ... 1.0)
        let passes = max(1, Int(round(strength * 5.0)))
        let sideWeight = 0.25 * min(1.0, max(0.2, strength))
        let centerWeight = 1.0 - 2.0 * sideWeight

        var src = leds
        var dst = leds
        for _ in 0..<passes {
            for i in 0..<n {
                let prevIdx = i > 0 ? (i - 1) : (wrapAround ? n - 1 : 0)
                let nextIdx = i < n - 1 ? (i + 1) : (wrapAround ? 0 : n - 1)
                let a = src[prevIdx]
                let b = src[i]
                let c = src[nextIdx]
                dst[i] = RGBColor(
                    r: a.r * sideWeight + b.r * centerWeight + c.r * sideWeight,
                    g: a.g * sideWeight + b.g * centerWeight + c.g * sideWeight,
                    b: a.b * sideWeight + b.b * centerWeight + c.b * sideWeight
                )
            }
            src = dst
        }
        return src
    }

    private func postProcess(_ color: RGBColor, params: SyncParameters) -> RGBColor {
        // Soft black-level noise gate: suppresses H.264/VP9 dark compression flicker on smoke/shadows
        let lum = max(color.r, color.g, color.b)
        var cleaned = color
        if lum < 0.06 {
            // Smoothstep rolloff from 0.025..0.06 so dark noise doesn't bounce 0 <-> 1 PWM
            let t = min(1.0, max(0.0, (lum - 0.025) / 0.035))
            let scale = t * t * (3.0 - 2.0 * t)
            cleaned = RGBColor(r: color.r * scale, g: color.g * scale, b: color.b * scale)
        }

        // Only apply saturation boost proportionally above near-black (avoids amplifying dark chroma noise)
        let satFactor = 1.0 + (params.saturationBoost - 1.0) * min(1.0, lum * 4.0)
        var out = cleaned.boostSaturation(satFactor)

        // Compensate for averaged video luminance + gamma compression using Sync Brightness Boost
        // Soft-knee curve keeps colors punchy & bright while preserving highlight detail without harsh clipping
        let boost = max(0.8, min(2.6, params.resolvedBrightnessBoost))
        if abs(boost - 1.0) > 0.01 {
            func lift(_ v: Double) -> Double {
                let x = v * boost
                // Soft shoulder above 0.85 so bright scenes stay rich instead of washing out to flat white
                return x <= 0.85 ? x : (0.85 + 0.15 * tanh((x - 0.85) / 0.35))
            }
            out = RGBColor(r: lift(out.r), g: lift(out.g), b: lift(out.b))
        }

        let floor = params.ambientFloor
        if floor > 0.001 {
            let outLum = max(out.r, out.g, out.b)
            if outLum < floor {
                let warmFloor = RGBColor(r: floor, g: floor * 0.92, b: floor * 0.80)
                out = RGBColor(
                    r: max(out.r, warmFloor.r),
                    g: max(out.g, warmFloor.g),
                    b: max(out.b, warmFloor.b)
                )
            }
        }
        return out
    }
}
