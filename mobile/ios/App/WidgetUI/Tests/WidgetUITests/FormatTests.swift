import XCTest
@testable import WidgetUI

final class FormatTests: XCTestCase {
    func testNullIsDashNeverADigit() {
        let outputs = [
            Fmt.percent(nil), Fmt.one(nil), Fmt.hm(minutes: nil), Fmt.signed(nil),
            Fmt.clock(ms: nil, zone: "UTC", h24: true), Fmt.clock(nil, zone: "UTC", h24: false), Fmt.day(nil),
        ]
        for s in outputs {
            XCTAssertEqual(s, "--")
            XCTAssertNil(s.rangeOfCharacter(from: .decimalDigits))
        }
    }

    func testNumbers() {
        XCTAssertEqual(Fmt.percent(72), "72")
        XCTAssertEqual(Fmt.percent(66.6), "67")
        XCTAssertEqual(Fmt.percent(0), "0")
        XCTAssertEqual(Fmt.one(9.4), "9.4")
        XCTAssertEqual(Fmt.one(0), "0.0")
        XCTAssertEqual(Fmt.hm(minutes: 444), "7:24")
        XCTAssertEqual(Fmt.hm(minutes: 475), "7:55")
        XCTAssertEqual(Fmt.hm(minutes: 59.6), "1:00")
        XCTAssertEqual(Fmt.signed(4), "+4")
        XCTAssertEqual(Fmt.signed(-28), "\u{2212}28")
    }

    func testClockHonoursTheSummaryZoneAndFormat() {
        let bedtime = 1797394500000.0   // 2026-12-15 23:15 in New York, 04:15 UTC the next day
        XCTAssertEqual(Fmt.clock(ms: bedtime, zone: "America/New_York", h24: true), "23:15")
        XCTAssertEqual(Fmt.clock(ms: bedtime, zone: "America/New_York", h24: false), "11:15 PM")
        XCTAssertEqual(Fmt.clock(ms: bedtime, zone: "UTC", h24: true), "04:15")
        XCTAssertEqual(Fmt.clock(ms: bedtime, zone: "Europe/Istanbul", h24: true), "07:15")
    }

    func testDay() {
        XCTAssertEqual(Fmt.day("2026-12-15"), "Tue, Dec 15")
        XCTAssertEqual(Fmt.day("garbage"), "--")
    }
}
