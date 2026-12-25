import Foundation
import Accelerate
import CoreAudio
import AudioToolbox
import AVFoundation
import SwiftUI

public enum AudioInputSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case systemAudio = "System Audio"
    case microphone  = "Microphone"

    public var id: String { rawValue }
}

public enum AudioVisualizerStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case spectrumMirror = "Spectrum Mirror"
    case bassPulse      = "Bass Pulse"
    case frequencySplit = "Tri-Band"
    case energyWave     = "Energy Wave"
    case stereoVU       = "Stereo VU"
    case chillAmbient   = "Chill Lounge"
    case strobeFlash    = "Beat Strobe"
    case auroraFlow     = "Aurora Flow"
    case fireEQ         = "Fire EQ"
    case dualComet      = "Dual Comet"
    case vinylWarmth    = "Vinyl Lo-Fi"
    case prismSpark     = "Prism Spark"

    public var id: String { rawValue }

    /// Whether this visualizer style uses the selectable Color Theme palette.
    /// Signature fixed-palette styles (Tri-Band, Stereo VU, Aurora Flow, Fire EQ, Vinyl Lo-Fi) lock their colors.
    public var supportsCustomTheme: Bool {
        switch self {
        case .spectrumMirror, .bassPulse, .energyWave, .chillAmbient, .strobeFlash, .dualComet, .prismSpark:
            return true
        case .frequencySplit, .stereoVU, .auroraFlow, .fireEQ, .vinylWarmth:
            return false
        }
    }

    public var icon: String {
        switch self {
        case .spectrumMirror: return "waveform"
        case .bassPulse:      return "speaker.wave.3.fill"
        case .frequencySplit: return "slider.vertical.3"
        case .energyWave:     return "water.waves"
        case .stereoVU:       return "chart.bar.fill"
        case .chillAmbient:   return "moon.stars.fill"
        case .strobeFlash:    return "bolt.fill"
        case .auroraFlow:     return "sparkles"
        case .fireEQ:         return "flame.fill"
        case .dualComet:      return "rays"
        case .vinylWarmth:    return "record.circle.fill"
        case .prismSpark:     return "diamond.fill"
        }
    }

    public var previewColors: [Color] {
        switch self {
        case .spectrumMirror: return [Color(red: 1.0, green: 0.25, blue: 0.55), Color(red: 0.45, green: 0.30, blue: 1.0), Color(red: 0.0, green: 0.85, blue: 1.0)]
        case .bassPulse:      return [Color(red: 1.0, green: 0.35, blue: 0.10), Color(red: 1.0, green: 0.65, blue: 0.15)]
        case .frequencySplit: return [Color(red: 1.0, green: 0.22, blue: 0.22), Color(red: 0.20, green: 0.90, blue: 0.45), Color(red: 0.15, green: 0.60, blue: 1.0)]
        case .energyWave:     return [Color(red: 0.0, green: 0.95, blue: 0.65), Color(red: 0.0, green: 0.65, blue: 1.0), Color(red: 0.60, green: 0.25, blue: 1.0)]
        case .stereoVU:       return [Color(red: 0.15, green: 0.90, blue: 0.40), Color(red: 1.0, green: 0.80, blue: 0.0), Color(red: 1.0, green: 0.22, blue: 0.22)]
        case .chillAmbient:   return [Color(red: 1.0, green: 0.62, blue: 0.25), Color(red: 0.85, green: 0.35, blue: 0.65)]
        case .strobeFlash:    return [Color.white, Color(red: 0.45, green: 0.72, blue: 1.0), Color(red: 0.55, green: 0.22, blue: 1.0)]
        case .auroraFlow:     return [Color(red: 0.0, green: 0.96, blue: 0.62), Color(red: 0.0, green: 0.72, blue: 1.0), Color(red: 0.55, green: 0.25, blue: 1.0)]
        case .fireEQ:         return [Color(red: 1.0, green: 0.16, blue: 0.0), Color(red: 1.0, green: 0.55, blue: 0.05), Color(red: 1.0, green: 0.85, blue: 0.20)]
        case .dualComet:      return [Color(red: 0.0, green: 0.90, blue: 1.0), Color(red: 0.68, green: 0.30, blue: 1.0), Color(red: 1.0, green: 0.15, blue: 0.55)]
        case .vinylWarmth:    return [Color(red: 1.0, green: 0.54, blue: 0.12), Color(red: 1.0, green: 0.76, blue: 0.34)]
        case .prismSpark:     return [Color(red: 1.0, green: 0.30, blue: 0.70), Color(red: 0.25, green: 0.85, blue: 1.0), Color.white]
        }
    }
}

public enum AudioColorPalette: String, Codable, CaseIterable, Identifiable, Sendable {
    case neonPrism   = "Neon Prism"
    case sunsetFire  = "Sunset Fire"
    case cyberpunk   = "Cyberpunk"
    case oceanPulse  = "Ocean"
    case matchSolid  = "Active Color"

    public var id: String { rawValue }

    public var swatchColor: Color {
        switch self {
        case .neonPrism:  return Color(red: 0.45, green: 0.55, blue: 1.0)
        case .sunsetFire: return Color(red: 1.0, green: 0.45, blue: 0.12)
        case .cyberpunk:  return Color(red: 1.0, green: 0.08, blue: 0.58)
        case .oceanPulse: return Color(red: 0.0, green: 0.78, blue: 0.95)
        case .matchSolid: return Color.white
        }
    }
}

public struct AudioVisualizerParams: Codable, Equatable, Sendable {
    public var source: AudioInputSource = .systemAudio
    public var style: AudioVisualizerStyle = .spectrumMirror
    public var palette: AudioColorPalette = .neonPrism
    public var brightnessBoost: Double? = 1.35 // 1.0x ... 2.5x luminance lift for softer styles
    public var sensitivity: Double = 0.65      // 0.15 ... 1.50
    public var smoothing: Double = 0.55        // 0.10 ... 0.90
    public var ambientFloor: Double = 0.0      // 0.00 = lights turn off cleanly when music pauses

    public var resolvedBrightnessBoost: Double {
        brightnessBoost ?? 1.35
    }
}

/// Real-time hardware-accelerated (vDSP FFT) System Audio & Microphone visualizer.
/// Uses Apple's native **CoreAudio Process Tap API** (`AudioHardwareCreateProcessTap`) for System Audio:
///   • Ultra-low latency direct audio IO callback
///   • Zero dummy video capture / zero WindowServer overhead
///   • NO purple "Currently Sharing" screen-recording pill in the menu bar!
public final class AudioVisualizerEngine: NSObject {
    public var onLEDFrame: (([RGBColor]) -> Void)?
    public var onSpectrumBars: (([Double]) -> Void)?
    public var onError: ((String) -> Void)?

    private let audioQueue = DispatchQueue(label: "com.lumasync.audio", qos: .userInteractive)
    private let renderQueue = DispatchQueue(label: "com.lumasync.audiorender", qos: .userInteractive)
    private let stateLock = NSLock()

    // CoreAudio Process Tap handles
    private var tapID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var tapChannelCount: Int = 2

    // Microphone fallback handle
    private var avEngine: AVAudioEngine?
    private var renderTimer: DispatchSourceTimer?

    private var layout = StripLayoutConfig()
    private var params = AudioVisualizerParams()
    private var accentColor = RGBColor(hex: "#FF8C3B")

    // FFT & DSP buffers (1024-sample real FFT)
    private let fftSize = 1024
    private let log2n: vDSP_Length = 10
    private var fftSetup: FFTSetup?
    private var hannWindow: [Float] = []
    private var ringBufferL: [Float] = []
    private var ringBufferR: [Float] = []
    private var ringIndex: Int = 0
    private var currentSampleRate: Double = 48000

    // Live DSP features (protected by stateLock)
    private var isActive: Bool = false
    private var lastAudioActiveTime: CFTimeInterval = 0
    private var bands: [Double] = Array(repeating: 0, count: 16)
    private var bassEnergy: Double = 0
    private var midEnergy: Double = 0
    private var trebleEnergy: Double = 0
    private var leftRMS: Double = 0
    private var rightRMS: Double = 0
    private var beatPulse: Double = 0
    private var rollingBassAvg: Double = 0.05
    private var agcPeak: Double = 0.15

    // Animation state
    private var prevLEDs: [RGBColor] = []
    private var waveHistory: [RGBColor] = []
    private var cometPositions: [(pos: Double, hue: Double, intensity: Double)] = []
    private var sparkleLevels: [Double] = []
    private var colorPhase: Double = 0
    private var lastBarEmit: CFTimeInterval = 0

    public override init() {
        super.init()
        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))
        hannWindow = Array(repeating: 0, count: fftSize)
        vDSP_hann_window(&hannWindow, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
        ringBufferL = Array(repeating: 0, count: fftSize)
        ringBufferR = Array(repeating: 0, count: fftSize)
    }

    deinit {
        if let setup = fftSetup {
            vDSP_destroy_fftsetup(setup)
        }
    }

    public func updateConfig(layout: StripLayoutConfig, params: AudioVisualizerParams, accentColor: RGBColor) {
        stateLock.withLock {
            self.layout = layout
            self.params = params
            self.accentColor = accentColor
            if self.prevLEDs.count != layout.ledCount {
                self.prevLEDs = Array(repeating: .black, count: layout.ledCount)
            }
        }
    }

    /// Synchronously prevents any more frames from being emitted (so switching back to Color mode
    /// is instantaneous and never overwritten by a trailing audio tick).
    public func cancelOutputImmediately() {
        stateLock.withLock {
            isActive = false
        }
        renderQueue.sync {
            self.renderTimer?.cancel()
            self.renderTimer = nil
        }
    }

    public func start(layout: StripLayoutConfig, params: AudioVisualizerParams, accentColor: RGBColor) async throws {
        await stop()

        stateLock.withLock {
            self.isActive = true
            self.lastAudioActiveTime = 0
            self.layout = layout
            self.params = params
            self.accentColor = accentColor
            self.prevLEDs = Array(repeating: .black, count: layout.ledCount)
            self.waveHistory = Array(repeating: .black, count: max(32, layout.ledCount))
            self.bands = Array(repeating: 0, count: 16)
            self.agcPeak = 0.15
            self.beatPulse = 0
        }

        switch params.source {
        case .systemAudio:
            if #available(macOS 14.2, *) {
                try startCoreAudioProcessTap()
            } else {
                throw NSError(domain: "LumaSync.CoreAudio", code: -1, userInfo: [NSLocalizedDescriptionKey: "System Audio Process Tap requires macOS 14.2 or later. Use Microphone mode instead."])
            }
        case .microphone:
            try startMicrophoneCapture()
        }

        startRenderLoop()
    }

    public func stop() async {
        cancelOutputImmediately()

        stopCoreAudioProcessTap()

        let activeAV: AVAudioEngine? = stateLock.withLock {
            let e = avEngine
            avEngine = nil
            return e
        }
        if let activeAV {
            activeAV.inputNode.removeTap(onBus: 0)
            activeAV.stop()
        }
    }

    // MARK: - CoreAudio Process Tap (No Screen Recording Pill!)

    @available(macOS 14.2, *)
    private func startCoreAudioProcessTap() throws {
        // 1. Create a global stereo mixdown tap (excluding our own process)
        let tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        tapDesc.name = "LumaSync System Audio Tap"
        tapDesc.uuid = UUID()
        tapDesc.isPrivate = true
        tapDesc.muteBehavior = .unmuted

        var newTapID = AudioObjectID(kAudioObjectUnknown)
        var status = AudioHardwareCreateProcessTap(tapDesc, &newTapID)
        guard status == noErr, newTapID != AudioObjectID(kAudioObjectUnknown) else {
            throw NSError(
                domain: "LumaSync.CoreAudio",
                code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "Failed to create CoreAudio Process Tap (code \(status)). Grant System Audio Recording in Privacy & Security."]
            )
        }
        self.tapID = newTapID

        // 2. Read the tap's native stream format (sample rate & channels)
        var asbd = AudioStreamBasicDescription()
        var propSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var formatAddress = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let fmtStatus = AudioObjectGetPropertyData(newTapID, &formatAddress, 0, nil, &propSize, &asbd)
        let sr = (fmtStatus == noErr && asbd.mSampleRate > 0) ? asbd.mSampleRate : 48000.0
        let ch = (fmtStatus == noErr && asbd.mChannelsPerFrame > 0) ? Int(asbd.mChannelsPerFrame) : 2

        stateLock.withLock {
            self.currentSampleRate = sr
            self.tapChannelCount = ch
        }

        // 3. Create a private aggregate device containing only the tap (no output rerouting!)
        let aggUID = "com.lumasync.audiotap.\(UUID().uuidString)"
        let tapUID = tapDesc.uuid.uuidString
        let aggDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey: "LumaSync Audio Tap",
            kAudioAggregateDeviceUIDKey: aggUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: tapUID,
                    kAudioSubTapDriftCompensationKey: true
                ]
            ]
        ]

        var newAggID = AudioObjectID(kAudioObjectUnknown)
        status = AudioHardwareCreateAggregateDevice(aggDesc as CFDictionary, &newAggID)
        guard status == noErr, newAggID != AudioObjectID(kAudioObjectUnknown) else {
            AudioHardwareDestroyProcessTap(newTapID)
            self.tapID = AudioObjectID(kAudioObjectUnknown)
            throw NSError(
                domain: "LumaSync.CoreAudio",
                code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "Failed to create CoreAudio aggregate device (code \(status))."]
            )
        }
        self.aggregateDeviceID = newAggID

        // 4. Attach real-time IOProc block to pull float PCM straight into our FFT queue
        var newIOProcID: AudioDeviceIOProcID?
        status = AudioDeviceCreateIOProcIDWithBlock(&newIOProcID, newAggID, audioQueue) { [weak self] _, inInputData, _, _, _ in
            guard let self else { return }
            let abl = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
            guard !abl.isEmpty, let data0 = abl[0].mData else { return }

            let channels = max(1, Int(abl[0].mNumberChannels))
            let totalFloats = Int(abl[0].mDataByteSize) / MemoryLayout<Float>.size
            guard totalFloats > 0 else { return }

            if abl.count >= 2, let data1 = abl[1].mData {
                // Non-interleaved stereo buffers
                let count0 = Int(abl[0].mDataByteSize) / MemoryLayout<Float>.size
                let count1 = Int(abl[1].mDataByteSize) / MemoryLayout<Float>.size
                let ptr0 = data0.assumingMemoryBound(to: Float.self)
                let ptr1 = data1.assumingMemoryBound(to: Float.self)
                let left = Array(UnsafeBufferPointer(start: ptr0, count: count0))
                let right = Array(UnsafeBufferPointer(start: ptr1, count: count1))
                self.ingestPCM(left: left, right: right)
            } else {
                // Interleaved stereo/mono float PCM
                let frames = totalFloats / channels
                guard frames > 0 else { return }
                let ptr = data0.assumingMemoryBound(to: Float.self)
                var left = [Float]()
                var right = [Float]()
                left.reserveCapacity(frames)
                right.reserveCapacity(frames)
                for i in 0..<frames {
                    let l = ptr[i * channels]
                    let r = channels > 1 ? ptr[i * channels + 1] : l
                    left.append(l)
                    right.append(r)
                }
                self.ingestPCM(left: left, right: right)
            }
        }

        guard status == noErr, let proc = newIOProcID else {
            stopCoreAudioProcessTap()
            throw NSError(
                domain: "LumaSync.CoreAudio",
                code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "Failed to start audio IO proc (code \(status))."]
            )
        }
        self.ioProcID = proc

        status = AudioDeviceStart(newAggID, proc)
        guard status == noErr else {
            stopCoreAudioProcessTap()
            throw NSError(
                domain: "LumaSync.CoreAudio",
                code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "Failed to start CoreAudio tap device (code \(status))."]
            )
        }
    }

    private func stopCoreAudioProcessTap() {
        let agg = aggregateDeviceID
        let proc = ioProcID
        let tap = tapID

        aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        ioProcID = nil
        tapID = AudioObjectID(kAudioObjectUnknown)

        if agg != AudioObjectID(kAudioObjectUnknown) {
            if let proc {
                AudioDeviceStop(agg, proc)
                AudioDeviceDestroyIOProcID(agg, proc)
            }
            AudioHardwareDestroyAggregateDevice(agg)
        }
        if tap != AudioObjectID(kAudioObjectUnknown) {
            if #available(macOS 14.2, *) {
                AudioHardwareDestroyProcessTap(tap)
            }
        }
    }

    // MARK: - Microphone (AVAudioEngine)

    private func startMicrophoneCapture() throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            throw NSError(domain: "LumaSync", code: 3, userInfo: [NSLocalizedDescriptionKey: "No microphone input available."])
        }

        stateLock.withLock {
            self.currentSampleRate = format.sampleRate
        }

        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let channelData = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            let chCount = Int(buffer.format.channelCount)
            guard frames > 0, chCount > 0 else { return }

            let left = Array(UnsafeBufferPointer(start: channelData[0], count: frames))
            let right = chCount > 1
                ? Array(UnsafeBufferPointer(start: channelData[1], count: frames))
                : left

            self.audioQueue.async {
                self.ingestPCM(left: left, right: right)
            }
        }

        try engine.start()
        stateLock.withLock {
            self.avEngine = engine
        }
    }

    // MARK: - vDSP FFT Analysis

    private func ingestPCM(left: [Float], right: [Float]) {
        let count = min(left.count, right.count)
        guard count > 0 else { return }

        var sumL: Float = 0
        var sumR: Float = 0
        vDSP_svesq(left, 1, &sumL, vDSP_Length(count))
        vDSP_svesq(right, 1, &sumR, vDSP_Length(count))
        let rmsL = Double(sqrt(sumL / Float(count)))
        let rmsR = Double(sqrt(sumR / Float(count)))

        for i in 0..<count {
            ringBufferL[ringIndex] = left[i]
            ringBufferR[ringIndex] = right[i]
            ringIndex = (ringIndex + 1) % fftSize
        }

        var mono = [Float](repeating: 0, count: fftSize)
        for i in 0..<fftSize {
            let idx = (ringIndex + i) % fftSize
            mono[i] = 0.5 * (ringBufferL[idx] + ringBufferR[idx]) * hannWindow[i]
        }

        guard let setup = fftSetup else { return }
        let halfN = fftSize / 2
        var real = [Float](repeating: 0, count: halfN)
        var imag = [Float](repeating: 0, count: halfN)

        real.withUnsafeMutableBufferPointer { rPtr in
            imag.withUnsafeMutableBufferPointer { iPtr in
                var split = DSPSplitComplex(realp: rPtr.baseAddress!, imagp: iPtr.baseAddress!)
                mono.withUnsafeBytes { raw in
                    let complexPtr = raw.bindMemory(to: DSPComplex.self)
                    vDSP_ctoz(complexPtr.baseAddress!, 2, &split, 1, vDSP_Length(halfN))
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
            }
        }

        var mags = [Float](repeating: 0, count: halfN)
        real.withUnsafeMutableBufferPointer { rPtr in
            imag.withUnsafeMutableBufferPointer { iPtr in
                var split = DSPSplitComplex(realp: rPtr.baseAddress!, imagp: iPtr.baseAddress!)
                vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(halfN))
            }
        }

        let normFactor = Float(fftSize)
        let sr = stateLock.withLock { currentSampleRate }
        let binHz = sr / Double(fftSize)

        let minHz = 35.0
        let maxHz = min(14000.0, sr * 0.45)
        var newBands = [Double](repeating: 0, count: 16)
        var maxBandVal = 0.001

        for b in 0..<16 {
            let f0 = minHz * pow(maxHz / minHz, Double(b) / 16.0)
            let f1 = minHz * pow(maxHz / minHz, Double(b + 1) / 16.0)
            let bin0 = max(1, min(halfN - 1, Int(floor(f0 / binHz))))
            let bin1 = max(bin0 + 1, min(halfN, Int(ceil(f1 / binHz))))
            var sum: Double = 0
            for k in bin0..<bin1 {
                sum += Double(sqrt(max(0, mags[k]))) / Double(normFactor)
            }
            let tilt = 1.0 + Double(b) * 0.14
            let val = (sum / Double(bin1 - bin0)) * tilt
            newBands[b] = val
            maxBandVal = max(maxBandVal, val)
        }

        let rawBass = newBands[0...3].reduce(0, +) / 4.0
        let rawMid  = newBands[4...10].reduce(0, +) / 7.0
        let rawTreb = newBands[11...15].reduce(0, +) / 5.0

        let isAudible = max(rmsL, rmsR) > 0.0025

        stateLock.withLock {
            if isAudible {
                lastAudioActiveTime = CACurrentMediaTime()
            }
            let targetPeak = max(0.035, max(maxBandVal, max(rmsL, rmsR)))
            if targetPeak > agcPeak {
                agcPeak = agcPeak * 0.72 + targetPeak * 0.28
            } else {
                agcPeak = max(0.04, agcPeak * 0.992 + targetPeak * 0.008)
            }

            let gain = (1.0 / max(0.04, agcPeak)) * params.sensitivity
            for i in 0..<16 {
                let scaled = min(1.0, pow(max(0, newBands[i] * gain), 0.85))
                let prev = bands[i]
                bands[i] = scaled > prev ? (prev * 0.22 + scaled * 0.78) : (prev * 0.70 + scaled * 0.30)
            }

            let nBass = min(1.0, rawBass * gain * 1.15)
            let nMid  = min(1.0, rawMid * gain * 1.05)
            let nTreb = min(1.0, rawTreb * gain * 1.15)

            bassEnergy = nBass > bassEnergy ? (bassEnergy * 0.18 + nBass * 0.82) : (bassEnergy * 0.74 + nBass * 0.26)
            midEnergy  = nMid  > midEnergy  ? (midEnergy * 0.22 + nMid * 0.78)  : (midEnergy * 0.78 + nMid * 0.22)
            trebleEnergy = nTreb > trebleEnergy ? (trebleEnergy * 0.22 + nTreb * 0.78) : (trebleEnergy * 0.78 + nTreb * 0.22)

            rollingBassAvg = rollingBassAvg * 0.94 + nBass * 0.06
            if nBass > rollingBassAvg * 1.35 && nBass > 0.20 {
                beatPulse = min(1.0, max(beatPulse, nBass))
            }

            leftRMS = min(1.0, rmsL * gain * 2.2)
            rightRMS = min(1.0, rmsR * gain * 2.2)
        }
    }

    // MARK: - 33 FPS LED Visualizer Renderer

    private func startRenderLoop() {
        renderQueue.async { [weak self] in
            guard let self else { return }
            self.renderTimer?.cancel()
            let t = DispatchSource.makeTimerSource(queue: self.renderQueue)
            t.schedule(deadline: .now(), repeating: .milliseconds(30))
            t.setEventHandler { [weak self] in
                self?.renderTick()
            }
            self.renderTimer = t
            t.resume()
        }
    }

    private func renderTick() {
        let nowTime = CACurrentMediaTime()
        let (active, isSilent, curLayout, curParams, curAccent, curBands, bass, mid, treble, rmsL, rmsR, pulse):
            (Bool, Bool, StripLayoutConfig, AudioVisualizerParams, RGBColor, [Double], Double, Double, Double, Double, Double, Double) = stateLock.withLock {
                guard isActive else {
                    return (false, true, layout, params, accentColor, [], 0, 0, 0, 0, 0, 0)
                }
                let silent = (nowTime - lastAudioActiveTime) > 0.40
                beatPulse *= silent ? 0.72 : 0.84
                let decay = silent ? 0.80 : 0.93
                for i in 0..<bands.count { bands[i] *= decay }
                bassEnergy *= decay
                midEnergy *= decay
                trebleEnergy *= decay
                leftRMS *= silent ? 0.76 : 0.90
                rightRMS *= silent ? 0.76 : 0.90
                return (true, silent, layout, params, accentColor, bands, bassEnergy, midEnergy, trebleEnergy, leftRMS, rightRMS, beatPulse)
            }

        guard active else { return }

        // When music is paused/silent, smoothly fade the strip completely OFF
        let effectiveFloor = isSilent ? 0.0 : curParams.ambientFloor

        colorPhase += 0.004 + bass * 0.012
        let n = max(1, curLayout.ledCount)
        var rawFrame = Array(repeating: RGBColor.black, count: n)

        switch curParams.style {
        case .spectrumMirror:
            let half = Double(max(1, n / 2))
            for i in 0..<n {
                let dist = abs(Double(i) - half) / half
                let bIdx = min(15, max(0, Int(dist * 15.0)))
                let level = max(effectiveFloor, curBands[bIdx])
                let col = paletteColor(t: dist, phase: colorPhase, palette: curParams.palette, accent: curAccent)
                rawFrame[i] = RGBColor(r: col.r * level, g: col.g * level, b: col.b * level)
            }

        case .bassPulse:
            let energy = max(effectiveFloor, min(1.0, bass * 0.75 + pulse * 0.45 + mid * 0.2))
            let baseCol = paletteColor(t: 0.25 + mid * 0.4, phase: colorPhase, palette: curParams.palette, accent: curAccent)
            let accentCol = paletteColor(t: 0.75, phase: colorPhase + 0.2, palette: curParams.palette, accent: curAccent)
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let edgeFade = 0.72 + 0.28 * sin(u * .pi)
                let c = baseCol.blended(with: accentCol, factor: treble * 0.45)
                let v = energy * edgeFade
                rawFrame[i] = RGBColor(r: c.r * v, g: c.g * v, b: c.b * v)
            }

        case .frequencySplit:
            let rCol = RGBColor(r: 1.0, g: 0.22, b: 0.08)
            let gCol = RGBColor(r: 0.12, g: 0.95, b: 0.45)
            let bCol = RGBColor(r: 0.15, g: 0.55, b: 1.0)
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let centerWeight = 1.0 - abs(u - 0.5) * 2.0
                let bW = max(effectiveFloor, bass * (0.4 + 0.6 * centerWeight))
                let mW = max(effectiveFloor * 0.6, mid * 0.9)
                let tW = max(effectiveFloor * 0.5, treble * (0.4 + 0.6 * (1.0 - centerWeight)))
                rawFrame[i] = RGBColor(
                    r: min(1, rCol.r * bW + gCol.r * mW + bCol.r * tW),
                    g: min(1, rCol.g * bW + gCol.g * mW + bCol.g * tW),
                    b: min(1, rCol.b * bW + gCol.b * mW + bCol.b * tW)
                )
            }

        case .energyWave:
            let energy = isSilent ? 0.0 : max(effectiveFloor, min(1.0, bass * 0.7 + mid * 0.35 + pulse * 0.35))
            let newColor = paletteColor(t: mid * 0.7 + treble * 0.3, phase: colorPhase, palette: curParams.palette, accent: curAccent)
            let head = RGBColor(r: newColor.r * energy, g: newColor.g * energy, b: newColor.b * energy)
            let halfCount = (n + 1) / 2
            if waveHistory.count != halfCount {
                waveHistory = Array(repeating: .black, count: halfCount)
            }
            waveHistory.insert(head, at: 0)
            if waveHistory.count > halfCount { waveHistory.removeLast() }
            let center = n / 2
            for i in 0..<n {
                let dist = min(halfCount - 1, abs(i - center))
                rawFrame[i] = waveHistory[dist]
            }

        case .stereoVU:
            // True Left & Right edge-only Stereo VU bars (bottom -> top on each side; top edge stays off!)
            let bd = curLayout.edgeBreakdown()
            let leftCount = max(1, bd.left)
            let rightCount = max(1, bd.right)
            let leftLevel = isSilent ? 0.0 : min(1.0, rmsL * 1.15) * Double(leftCount)
            let rightLevel = isSilent ? 0.0 : min(1.0, rmsR * 1.15) * Double(rightCount)

            func vuColor(pos: Int, total: Int, level: Double) -> RGBColor {
                let fPos = Double(pos)
                guard fPos < level else { return .black }
                // Smooth sub-pixel tip intensity for silky bar movement
                let tipAlpha = min(1.0, level - fPos)
                let ratio = fPos / Double(max(1, total - 1))
                let col: RGBColor
                if ratio < 0.55 {
                    col = RGBColor(r: 0.08, g: 0.96, b: 0.40) // Studio green
                } else if ratio < 0.82 {
                    col = RGBColor(r: 1.0, g: 0.76, b: 0.04)  // Amber / yellow
                } else {
                    col = RGBColor(r: 1.0, g: 0.14, b: 0.12)  // Peak red
                }
                return RGBColor(r: col.r * tipAlpha, g: col.g * tipAlpha, b: col.b * tipAlpha)
            }

            switch curLayout.direction {
            case .counterClockwise:
                // Physical order: Right (bottom->top), Top (right->left -> OFF), Left (top->bottom)
                for r in 0..<min(bd.right, n) {
                    rawFrame[r] = vuColor(pos: r, total: rightCount, level: rightLevel)
                }
                let leftStart = bd.right + bd.top
                for l in 0..<bd.left {
                    let physIdx = leftStart + (bd.left - 1 - l) // Reverse so l=0 is bottom-left!
                    if physIdx >= 0 && physIdx < n {
                        rawFrame[physIdx] = vuColor(pos: l, total: leftCount, level: leftLevel)
                    }
                }
            case .clockwise:
                // Physical order: Left (bottom->top), Top (left->right -> OFF), Right (top->bottom)
                for l in 0..<min(bd.left, n) {
                    rawFrame[l] = vuColor(pos: l, total: leftCount, level: leftLevel)
                }
                let rightStart = bd.left + bd.top
                for r in 0..<bd.right {
                    let physIdx = rightStart + (bd.right - 1 - r) // Reverse so r=0 is bottom-right!
                    if physIdx >= 0 && physIdx < n {
                        rawFrame[physIdx] = vuColor(pos: r, total: rightCount, level: rightLevel)
                    }
                }
            }

        case .chillAmbient:
            let swell = isSilent ? 0.0 : max(effectiveFloor + 0.12, min(1.0, 0.25 + bass * 0.45 + mid * 0.35))
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let wave = 0.5 + 0.5 * sin(u * 4.0 + colorPhase * 2.5)
                let col = paletteColor(t: wave * 0.6, phase: colorPhase * 0.5, palette: curParams.palette, accent: curAccent)
                rawFrame[i] = RGBColor(r: col.r * swell, g: col.g * swell, b: col.b * swell)
            }

        case .strobeFlash:
            // Tight club/EDM beat flashes over a moody low glow
            let flash = isSilent ? 0.0 : pow(min(1.0, pulse * 1.15), 1.4)
            let baseGlow = isSilent ? 0.0 : max(effectiveFloor, mid * 0.28)
            let baseCol = paletteColor(t: 0.35, phase: colorPhase * 1.5, palette: curParams.palette, accent: curAccent)
            let flashCol = RGBColor.white.blended(with: paletteColor(t: 0.8, phase: colorPhase * 2.0, palette: curParams.palette, accent: curAccent), factor: 0.35)
            for i in 0..<n {
                let c = baseCol.blended(with: flashCol, factor: flash)
                let v = min(1.0, baseGlow + flash * 0.95)
                rawFrame[i] = RGBColor(r: c.r * v, g: c.g * v, b: c.b * v)
            }

        case .auroraFlow:
            // Northern lights curtains surging with vocals & bass
            let energy = isSilent ? 0.0 : max(effectiveFloor, min(1.0, 0.22 + bass * 0.55 + mid * 0.40))
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let w1 = 0.5 + 0.5 * sin(u * 5.5 + colorPhase * 3.2)
                let w2 = 0.5 + 0.5 * sin(u * 9.0 - colorPhase * 2.4 + treble * 2.0)
                let c1 = RGBColor(r: 0.0, g: 0.96, b: 0.62)
                let c2 = RGBColor(r: 0.0, g: 0.70, b: 1.0)
                let c3 = RGBColor(r: 0.58, g: 0.22, b: 1.0)
                let col = c1.blended(with: c2, factor: w1).blended(with: c3, factor: w2 * (0.45 + treble * 0.45))
                let curtain = energy * (0.65 + 0.35 * w1)
                rawFrame[i] = RGBColor(r: col.r * curtain, g: col.g * curtain, b: col.b * curtain)
            }

        case .fireEQ:
            // Twin rising flames climbing up both sides of the monitor from bottom corners
            let half = max(1, n / 2)
            let leftHeight = isSilent ? 0.0 : min(1.0, (rmsL * 0.65 + bass * 0.55)) * Double(half)
            let rightHeight = isSilent ? 0.0 : min(1.0, (rmsR * 0.65 + bass * 0.55)) * Double(n - half)
            let isCCW = curLayout.direction == .counterClockwise
            for i in 0..<n {
                let isRightHalf = isCCW ? (i < half) : (i >= half)
                let pos = Double(isCCW ? (isRightHalf ? i : (n - 1 - i)) : (isRightHalf ? (n - 1 - i) : i))
                let limit = isRightHalf ? rightHeight : leftHeight
                if pos < limit {
                    let ratio = pos / max(1.0, limit)
                    let flicker = 0.85 + 0.15 * sin(pos * 1.4 + colorPhase * 12.0)
                    let deepRed = RGBColor(r: 1.0, g: 0.12, b: 0.0)
                    let orange = RGBColor(r: 1.0, g: 0.48, b: 0.03)
                    let gold = RGBColor(r: 1.0, g: 0.88, b: 0.25)
                    let col = ratio < 0.55
                        ? deepRed.blended(with: orange, factor: ratio / 0.55)
                        : orange.blended(with: gold, factor: (ratio - 0.55) / 0.45)
                    rawFrame[i] = RGBColor(r: col.r * flicker, g: col.g * flicker, b: col.b * flicker)
                } else {
                    let f = effectiveFloor
                    rawFrame[i] = RGBColor(r: f * 0.9, g: f * 0.25, b: 0.0)
                }
            }

        case .dualComet:
            // Spawn twin comets from top-center on beats racing down both sides
            if !isSilent && pulse > 0.42 && (cometPositions.last.map({ $0.pos > 0.18 }) ?? true) {
                let h = (colorPhase * 0.9).truncatingRemainder(dividingBy: 1.0)
                cometPositions.append((pos: 0.0, hue: h, intensity: min(1.0, pulse * 1.1)))
                if cometPositions.count > 6 { cometPositions.removeFirst() }
            }
            for idx in (0..<cometPositions.count).reversed() {
                cometPositions[idx].pos += 0.045 + bass * 0.03
                cometPositions[idx].intensity *= 0.965
                if cometPositions[idx].pos > 1.25 || cometPositions[idx].intensity < 0.04 {
                    cometPositions.remove(at: idx)
                }
            }
            let half = Double(max(1, n / 2))
            for i in 0..<n {
                let dist = abs(Double(i) - half) / half // 0 at top center, 1 at bottom corners
                var rSum = 0.0, gSum = 0.0, bSum = 0.0
                for c in cometPositions {
                    let d = abs(dist - c.pos)
                    if d < 0.18 {
                        let tail = pow(1.0 - d / 0.18, 2.0) * c.intensity
                        let col = paletteColor(t: c.hue, phase: colorPhase, palette: curParams.palette, accent: curAccent)
                        rSum += col.r * tail
                        gSum += col.g * tail
                        bSum += col.b * tail
                    }
                }
                let bg = isSilent ? 0.0 : max(effectiveFloor, bass * 0.12)
                rawFrame[i] = RGBColor(r: min(1, rSum + bg * 0.25), g: min(1, gSum + bg * 0.25), b: min(1, bSum + bg * 0.45))
            }

        case .vinylWarmth:
            // Warm lo-fi / acoustic glow that breathes gently with low-mid warmth
            let warmth = isSilent ? 0.0 : max(effectiveFloor, min(1.0, 0.22 + bass * 0.48 + mid * 0.35))
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let sway = 0.5 + 0.5 * sin(u * 3.14 + colorPhase * 1.8)
                let k = 2100.0 + sway * 750.0 + treble * 650.0
                let col = RGBColor.fromKelvin(k)
                let v = warmth * (0.82 + 0.18 * sway)
                rawFrame[i] = RGBColor(r: col.r * v, g: col.g * v, b: col.b * v)
            }

        case .prismSpark:
            // Treble-reactive crystal sparkles dancing over a bass-driven palette backdrop
            if sparkleLevels.count != n {
                sparkleLevels = Array(repeating: 0, count: n)
            }
            for i in 0..<n {
                sparkleLevels[i] *= 0.80
            }
            if !isSilent && treble > 0.22 {
                let sparkCount = max(1, Int(treble * 6.0))
                for _ in 0..<sparkCount {
                    let idx = Int.random(in: 0..<n)
                    sparkleLevels[idx] = min(1.0, treble * 1.25)
                }
            }
            let bgEnergy = isSilent ? 0.0 : max(effectiveFloor, min(0.75, bass * 0.55 + mid * 0.25))
            for i in 0..<n {
                let u = Double(i) / Double(max(1, n - 1))
                let bgCol = paletteColor(t: u, phase: colorPhase, palette: curParams.palette, accent: curAccent)
                let spark = sparkleLevels[i]
                let base = RGBColor(r: bgCol.r * bgEnergy, g: bgCol.g * bgEnergy, b: bgCol.b * bgEnergy)
                rawFrame[i] = base.blended(with: .white, factor: spark)
            }
        }

        // Apply Audio Brightness Boost (soft-knee lift so softer styles stay vivid without harsh clipping)
        let boost = max(0.8, min(2.6, curParams.resolvedBrightnessBoost))
        if abs(boost - 1.0) > 0.01 && !isSilent {
            func lift(_ v: Double) -> Double {
                let x = v * boost
                return x <= 0.85 ? x : (0.85 + 0.15 * tanh((x - 0.85) / 0.35))
            }
            for i in 0..<n {
                rawFrame[i] = RGBColor(r: lift(rawFrame[i].r), g: lift(rawFrame[i].g), b: lift(rawFrame[i].b))
            }
        }

        let alpha = 1.0 - min(0.90, max(0.08, curParams.smoothing))
        if prevLEDs.count != n {
            prevLEDs = rawFrame
        } else {
            for i in 0..<n {
                prevLEDs[i] = prevLEDs[i].blended(with: rawFrame[i], factor: alpha)
            }
        }

        onLEDFrame?(prevLEDs)

        let now = CACurrentMediaTime()
        if now - lastBarEmit >= 0.05 {
            lastBarEmit = now
            let uiBars = Array(curBands.prefix(12))
            DispatchQueue.main.async { [weak self] in
                self?.onSpectrumBars?(uiBars)
            }
        }
    }

    private func paletteColor(t: Double, phase: Double, palette: AudioColorPalette, accent: RGBColor) -> RGBColor {
        let u = min(1, max(0, t))
        switch palette {
        case .neonPrism:
            let hue = (u * 0.72 + phase * 0.25).truncatingRemainder(dividingBy: 1.0)
            return RGBColor(hue: hue, saturation: 0.95, brightness: 1.0)
        case .sunsetFire:
            let c1 = RGBColor(r: 1.0, g: 0.18, b: 0.05)
            let c2 = RGBColor(r: 1.0, g: 0.58, b: 0.10)
            let c3 = RGBColor(r: 0.85, g: 0.15, b: 0.55)
            return u < 0.5 ? c1.blended(with: c2, factor: u * 2) : c2.blended(with: c3, factor: (u - 0.5) * 2)
        case .cyberpunk:
            let c1 = RGBColor(r: 1.0, g: 0.0, b: 0.55)
            let c2 = RGBColor(r: 0.48, g: 0.15, b: 1.0)
            let c3 = RGBColor(r: 0.0, g: 0.90, b: 1.0)
            return u < 0.5 ? c1.blended(with: c2, factor: u * 2) : c2.blended(with: c3, factor: (u - 0.5) * 2)
        case .oceanPulse:
            let c1 = RGBColor(r: 0.0, g: 0.28, b: 0.85)
            let c2 = RGBColor(r: 0.0, g: 0.75, b: 0.95)
            let c3 = RGBColor(r: 0.20, g: 1.0, b: 0.75)
            return u < 0.5 ? c1.blended(with: c2, factor: u * 2) : c2.blended(with: c3, factor: (u - 0.5) * 2)
        case .matchSolid:
            return accent
        }
    }
}
