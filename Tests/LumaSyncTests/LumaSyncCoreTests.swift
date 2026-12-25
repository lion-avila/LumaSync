import XCTest
@testable import LumaSync

final class LumaSyncCoreTests: XCTestCase {

    // MARK: - Robobloq HID Protocol

    func testReadDeviceInfoPacketAndChecksum() {
        let proto = RobobloqProtocol()
        let pkt = proto.readDeviceInfoPacket()
        XCTAssertEqual(pkt.count, 6)
        XCTAssertEqual(pkt[0], 0x52) // 'R'
        XCTAssertEqual(pkt[1], 0x42) // 'B'
        XCTAssertEqual(pkt[2], 6)
        XCTAssertEqual(pkt[4], RobobloqAction.readDeviceInfo.rawValue)
        let expectedChecksum = RobobloqProtocol.checksum(Array(pkt.dropLast()))
        XCTAssertEqual(pkt.last, expectedChecksum)
    }

    func testParseDeviceInfoResponse() {
        // Real response captured from Robobloq 0x1A86:0xFE07 firmware 1.9.4
        let raw: [UInt8] = [
            0x52, 0x42, 0x19, 0x03, 0x82,
            0x00, 0x05, 0x01,             // modelID = 000501
            0x1b,                         // displaySize = 27
            0x01, 0x00,
            0x41,                         // lampsAmount = 65
            0xcd, 0xab, 0xe8, 0x19, 0x2e, 0xbd, 0xe3, 0x82, // uuid
            0xe5,
            0x01, 0x09, 0x04              // fw 1.9.4
        ]
        let info = RobobloqProtocol.parseDeviceInfo(raw)
        XCTAssertNotNil(info)
        XCTAssertEqual(info?.modelID, "000501")
        XCTAssertEqual(info?.displaySize, 27)
        XCTAssertEqual(info?.lampsAmount, 65)
        XCTAssertEqual(info?.firmwareVersion, "1.9.4")
    }

    func testPerLEDPacketRunLengthEncodingAndChunking() {
        let proto = RobobloqProtocol()
        // 65 identical LEDs should compress into a single 5-byte run + trailing off run
        let leds = Array(repeating: (UInt8(120), UInt8(70), UInt8(45)), count: 65)
        let pkt = proto.setPerLEDColorsPacket(leds)
        XCTAssertEqual(pkt[0], 0x53) // 'S'
        XCTAssertEqual(pkt[1], 0x43) // 'C'
        XCTAssertEqual(pkt[5], RobobloqAction.setSyncScreen.rawValue)
        XCTAssertEqual(pkt.count, 7 + 10) // 2 sections * 5 bytes + 7 header/checksum

        let chunks = RobobloqProtocol.chunkForHID(pkt)
        XCTAssertEqual(chunks.count, 1)
        XCTAssertEqual(chunks[0].count, 64)
        XCTAssertEqual(pkt.last, RobobloqProtocol.checksum(Array(pkt.dropLast())))
    }

    // MARK: - Color Calibration & USB Power Cap

    func testBalancedLEDWhiteCalibrationPreservesUSBPowerCap() {
        let profile = ColorCalibrationProfile.balancedLED
        let (r, g, b) = profile.transform(.white, brightness: 1.0)
        // Must respect USB safe power cap R+G+B <= 255
        XCTAssertLessThanOrEqual(Int(r) + Int(g) + Int(b), 255)
        // Red must be higher than Green, and Green higher than Blue (tames blue LEDs)
        XCTAssertGreaterThan(r, g)
        XCTAssertGreaterThan(g, b)
        // Exact gray-wall calibration targets (~139, 70, 46)
        XCTAssertEqual(r, 139)
        XCTAssertEqual(g, 70)
        XCTAssertEqual(b, 46)
    }

    func testWireOrderMapping() {
        XCTAssertEqual(WireOrder.rgb.map(r: 10, g: 20, b: 30).0, 10)
        XCTAssertEqual(WireOrder.grb.map(r: 10, g: 20, b: 30).0, 20)
        XCTAssertEqual(WireOrder.bgr.map(r: 10, g: 20, b: 30).0, 30)
    }

    func testRGBColorHexAndKelvinConversions() {
        let c = RGBColor(hex: "#FF8C3B")
        XCTAssertEqual(c.hexString, "#FF8C3B")

        let warm = RGBColor.fromKelvin(2700)
        let cool = RGBColor.fromKelvin(6500)
        XCTAssertGreaterThan(warm.r, warm.b)
        XCTAssertGreaterThan(cool.b, warm.b)
    }

    // MARK: - Strip Layout & Circadian Schedule

    func testStripLayoutEdgeBreakdownMatchesTotalLEDs() {
        let threeEdge = StripLayoutConfig(ledCount: 65, edgeCount: 3, direction: .counterClockwise)
        let b3 = threeEdge.edgeBreakdown()
        XCTAssertEqual(b3.left + b3.top + b3.right + b3.bottom, 65)
        XCTAssertEqual(b3.bottom, 0)

        let fourEdge = StripLayoutConfig(ledCount: 80, edgeCount: 4, direction: .clockwise)
        let b4 = fourEdge.edgeBreakdown()
        XCTAssertEqual(b4.left + b4.top + b4.right + b4.bottom, 80)
        XCTAssertGreaterThan(b4.bottom, 0)
    }

    func testCircadianDaytimeAndNighttimeEvaluation() {
        var cfg = CircadianConfig()
        cfg.dayKelvin = 5500
        cfg.nightKelvin = 2700
        cfg.sunriseHour = 7.0
        cfg.sunsetHour = 18.5

        let cal = Calendar.current
        let noon = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12, minute: 0))!
        let midnight = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 23, minute: 30))!

        let dayEval = cfg.evaluate(date: noon)
        XCTAssertEqual(dayEval.kelvin, 5500)
        XCTAssertEqual(dayEval.phaseName, "Daytime")

        let nightEval = cfg.evaluate(date: midnight)
        XCTAssertEqual(nightEval.kelvin, 2700)
        XCTAssertEqual(nightEval.phaseName, "Nighttime")
    }
}
