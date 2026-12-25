import Foundation
import IOKit.hid
import AppKit

public enum HIDConnectionState: Equatable {
    case disconnected
    case connecting
    case blockedByLegacySyncLight
    case connected(RobobloqDeviceInfo)
    case error(String)

    public var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }
}

/// Manages direct, non-blocking USB HID communication with Robobloq SyncLight hardware (0x1A86:0xFE07).
/// Uses latest-frame coalescing so 120Hz slider/color drags NEVER build up a backlog of stale packets.
public final class HIDController {
    public var onStateChanged: ((HIDConnectionState) -> Void)?

    private let hidQueue = DispatchQueue(label: "com.lumasync.hid", qos: .userInteractive)
    private let protocolBuilder = RobobloqProtocol()
    private let frameLock = NSLock()

    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private var inputBuffer: UnsafeMutablePointer<UInt8>?
    private var inputBufferSize: Int = 64
    private var maxOutputReportSize: Int = 64
    private var pendingDeviceInfoReply: ((RobobloqDeviceInfo) -> Void)?

    // Latest-frame coalescing state (prevents queue lag during rapid slider/color drags or 60fps sync)
    private var pendingPacket: [UInt8]?
    private var isDrainScheduled: Bool = false

    private var currentState: HIDConnectionState = .disconnected {
        didSet {
            if oldValue != currentState {
                let st = currentState
                DispatchQueue.main.async { [weak self] in
                    self?.onStateChanged?(st)
                }
            }
        }
    }

    public init() {}

    deinit {
        stop()
    }

    public func start() {
        hidQueue.async { [weak self] in
            self?.setupManager()
        }
    }

    public func stop() {
        hidQueue.async { [weak self] in
            self?.closeDevice()
            if let mgr = self?.manager {
                IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
                IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
                self?.manager = nil
            }
        }
    }

    public func reconnect() {
        hidQueue.async { [weak self] in
            self?.closeDevice()
            self?.scanAndConnect()
        }
    }

    public static func isLegacySyncLightRunning() -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.robobloq.synclight").isEmpty == false
    }

    public func quitLegacySyncLightAndReconnect() {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.robobloq.synclight")
        for app in apps {
            app.terminate()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            let remaining = NSRunningApplication.runningApplications(withBundleIdentifier: "com.robobloq.synclight")
            for app in remaining {
                app.forceTerminate()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.reconnect()
            }
        }
    }

    private func setupManager() {
        if manager != nil {
            scanAndConnect()
            return
        }

        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: RobobloqProtocol.vendorID,
            kIOHIDProductIDKey as String: RobobloqProtocol.productID,
            kIOHIDPrimaryUsagePageKey as String: RobobloqProtocol.usagePage
        ]
        IOHIDManagerSetDeviceMatching(mgr, matching as CFDictionary)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        let matchCallback: IOHIDDeviceCallback = { context, _, _, _ in
            guard let context else { return }
            let controller = Unmanaged<HIDController>.fromOpaque(context).takeUnretainedValue()
            controller.hidQueue.async {
                if !controller.currentState.isConnected {
                    controller.scanAndConnect()
                }
            }
        }

        let removeCallback: IOHIDDeviceCallback = { context, _, _, removedDev in
            guard let context else { return }
            let controller = Unmanaged<HIDController>.fromOpaque(context).takeUnretainedValue()
            controller.hidQueue.async {
                if let active = controller.device, active === removedDev {
                    controller.closeDevice()
                    controller.currentState = .disconnected
                }
            }
        }

        IOHIDManagerRegisterDeviceMatchingCallback(mgr, matchCallback, selfPtr)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, removeCallback, selfPtr)
        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

        let openRes = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = mgr

        if openRes == kIOReturnExclusiveAccess {
            if Self.isLegacySyncLightRunning() {
                currentState = .blockedByLegacySyncLight
            } else {
                currentState = .error("USB HID device is in use by another app.")
            }
            return
        }

        scanAndConnect()
    }

    private func scanAndConnect() {
        guard let mgr = manager else { return }
        guard let deviceSet = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>, !deviceSet.isEmpty else {
            if Self.isLegacySyncLightRunning() {
                currentState = .blockedByLegacySyncLight
            } else {
                currentState = .disconnected
            }
            return
        }

        guard let target = deviceSet.first(where: { dev in
            let page = IOHIDDeviceGetProperty(dev, kIOHIDPrimaryUsagePageKey as CFString) as? Int ?? 0
            return page == RobobloqProtocol.usagePage
        }) ?? deviceSet.first else {
            currentState = .disconnected
            return
        }

        currentState = .connecting

        var res = IOHIDDeviceOpen(target, IOOptionBits(kIOHIDOptionsTypeNone))
        if res == kIOReturnExclusiveAccess {
            if Self.isLegacySyncLightRunning() {
                currentState = .blockedByLegacySyncLight
            } else {
                currentState = .error("USB light bar is busy (exclusive access held by another process).")
            }
            return
        }
        if res != kIOReturnSuccess {
            res = IOHIDDeviceOpen(target, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
            guard res == kIOReturnSuccess else {
                if Self.isLegacySyncLightRunning() {
                    currentState = .blockedByLegacySyncLight
                } else {
                    currentState = .error("Could not open USB HID device (code \(res)).")
                }
                return
            }
        }

        self.device = target
        self.maxOutputReportSize = (IOHIDDeviceGetProperty(target, kIOHIDMaxOutputReportSizeKey as CFString) as? Int) ?? 64
        if self.maxOutputReportSize <= 0 { self.maxOutputReportSize = 64 }

        let maxIn = (IOHIDDeviceGetProperty(target, kIOHIDMaxInputReportSizeKey as CFString) as? Int) ?? 64
        self.inputBufferSize = max(64, maxIn)
        let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: self.inputBufferSize)
        self.inputBuffer = buf

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let reportCallback: IOHIDReportCallback = { context, _, _, _, _, report, reportLength in
            guard let context, reportLength > 0 else { return }
            let controller = Unmanaged<HIDController>.fromOpaque(context).takeUnretainedValue()
            let bytes = Array(UnsafeBufferPointer(start: report, count: reportLength))
            controller.handleInputReport(bytes)
        }

        IOHIDDeviceRegisterInputReportCallback(target, buf, self.inputBufferSize, reportCallback, selfPtr)
        IOHIDDeviceScheduleWithRunLoop(target, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

        performHandshake()
    }

    private func performHandshake() {
        var didReply = false
        pendingDeviceInfoReply = { [weak self] info in
            guard let self, !didReply else { return }
            didReply = true
            self.pendingDeviceInfoReply = nil
            self.sendRawPacket(self.protocolBuilder.setOpenUrlPacket(false))
            self.sendRawPacket(self.protocolBuilder.setBrightnessPacket(255))
            self.currentState = .connected(info)
        }

        let infoPkt = protocolBuilder.readDeviceInfoPacket()
        let ok = sendRawPacket(infoPkt)
        if !ok {
            closeDevice()
            currentState = .error("Failed to send handshake to light bar.")
            return
        }

        hidQueue.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, !didReply, self.device != nil else { return }
            didReply = true
            self.pendingDeviceInfoReply = nil
            let fallback = RobobloqDeviceInfo(
                modelID: "000501",
                uuid: "robobloq-hid",
                displaySize: 27,
                lampsAmount: 65,
                firmwareVersion: "1.0"
            )
            self.sendRawPacket(self.protocolBuilder.setOpenUrlPacket(false))
            self.sendRawPacket(self.protocolBuilder.setBrightnessPacket(255))
            self.currentState = .connected(fallback)
        }
    }

    private func handleInputReport(_ bytes: [UInt8]) {
        hidQueue.async { [weak self] in
            guard let self else { return }
            if let info = RobobloqProtocol.parseDeviceInfo(bytes) {
                self.pendingDeviceInfoReply?(info)
            }
        }
    }

    private func closeDevice() {
        pendingDeviceInfoReply = nil
        frameLock.withLock {
            pendingPacket = nil
            isDrainScheduled = false
        }
        if let dev = device {
            IOHIDDeviceUnscheduleFromRunLoop(dev, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            device = nil
        }
        if let buf = inputBuffer {
            buf.deallocate()
            inputBuffer = nil
        }
    }

    /// Coalesces rapid lighting frames: if a previous frame hasn't been sent yet, replaces it
    /// with the newest frame so the strip always tracks your finger with ~1ms latency.
    private func enqueueCoalescedFrame(_ packet: [UInt8]) {
        let shouldSchedule: Bool = frameLock.withLock {
            pendingPacket = packet
            if !isDrainScheduled {
                isDrainScheduled = true
                return true
            }
            return false
        }
        if shouldSchedule {
            hidQueue.async { [weak self] in
                self?.drainCoalescedFrames()
            }
        }
    }

    private func drainCoalescedFrames() {
        while true {
            let next: [UInt8]? = frameLock.withLock {
                if let pkt = pendingPacket {
                    pendingPacket = nil
                    return pkt
                } else {
                    isDrainScheduled = false
                    return nil
                }
            }
            guard let pkt = next else { return }
            sendRawPacket(pkt)
        }
    }

    @discardableResult
    private func sendRawPacket(_ packet: [UInt8]) -> Bool {
        guard let dev = device else { return false }
        let chunks = RobobloqProtocol.chunkForHID(packet, reportSize: maxOutputReportSize)
        for chunk in chunks {
            let status = chunk.withUnsafeBufferPointer { ptr -> IOReturn in
                guard let base = ptr.baseAddress else { return kIOReturnBadArgument }
                return IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, 0, base, chunk.count)
            }
            if status != kIOReturnSuccess {
                if status == kIOReturnNotAttached || status == kIOReturnNoDevice {
                    closeDevice()
                    currentState = .disconnected
                }
                return false
            }
        }
        return true
    }

    // MARK: - Public Lighting Commands

    public func setHardwareBrightness(_ value: UInt8) {
        hidQueue.async { [weak self] in
            guard let self, self.device != nil else { return }
            self.sendRawPacket(self.protocolBuilder.setBrightnessPacket(value))
        }
    }

    /// Sets a solid calibrated RGB color across the strip (coalesced for instant 120Hz slider dragging).
    public func setSolidColor(r: UInt8, g: UInt8, b: UInt8, lampsAmount: Int) {
        let pkt = protocolBuilder.setSolidColorPacket(r: r, g: g, b: b, lampsAmount: lampsAmount)
        enqueueCoalescedFrame(pkt)
    }

    /// Streams per-LED calibrated RGB values ("SC" protocol, coalesced so frames never pile up).
    public func setPerLEDColors(_ leds: [(UInt8, UInt8, UInt8)]) {
        let pkt = protocolBuilder.setPerLEDColorsPacket(leds)
        enqueueCoalescedFrame(pkt)
    }

    /// Turns off all LEDs cleanly (cancels any pending frames first).
    public func turnOff(lampsAmount: Int) {
        frameLock.withLock {
            pendingPacket = nil
        }
        hidQueue.async { [weak self] in
            guard let self, self.device != nil else { return }
            self.sendRawPacket(self.protocolBuilder.setSolidColorPacket(r: 0, g: 0, b: 0, lampsAmount: lampsAmount))
            self.sendRawPacket(self.protocolBuilder.turnOffPacket())
        }
    }
}
