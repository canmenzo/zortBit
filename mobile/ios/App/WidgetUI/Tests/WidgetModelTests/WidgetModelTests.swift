import XCTest
@testable import WidgetModel

final class WidgetModelTests: XCTestCase {
    private func fixture() throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "summary", withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    func testCanonicalFixtureDecodes() throws {
        let s = try JSONDecoder().decode(WidgetSummary.self, from: fixture())
        XCTAssertEqual(s.v, 1)
        XCTAssertEqual(s.recovery.value, 72)
        XCTAssertEqual(s.recoveryWeek.count, 7)
        XCTAssertNil(s.recoveryWeek[3].value)
        XCTAssertEqual(s.energy.value?.curve.count, 3)
        XCTAssertEqual(s.planner.value?.plans.first?.key, "peak")
        XCTAssertEqual(s.pulseAge.value?.deltaYears, -2.9)
        XCTAssertNil(s.dialsReason)
    }

    func testEmbeddedSampleMatchesFixture() throws {
        XCTAssertEqual(Data((Samples.canonicalJSON + "\n").utf8), try fixture())
    }

    func testUnknownReasonDecodesToNoData() throws {
        let json = #"{ "value": null, "reason": "made_up_code", "provisional": false }"#
        let m = try JSONDecoder().decode(Metric<Double>.self, from: Data(json.utf8))
        XCTAssertEqual(m.reason, .no_data)
    }

    func testMetricWithoutNightsLeftDecodes() throws {
        let json = #"{ "value": 3.5, "reason": null, "provisional": true }"#
        let m = try JSONDecoder().decode(Metric<Double>.self, from: Data(json.utf8))
        XCTAssertEqual(m.value, 3.5)
        XCTAssertNil(m.nightsLeft)
        XCTAssertTrue(m.provisional)
    }

    func testMetricWithNightsLeftDecodes() throws {
        let json = #"{ "value": null, "reason": "calibrating", "provisional": false, "nightsLeft": 3 }"#
        let m = try JSONDecoder().decode(Metric<Double>.self, from: Data(json.utf8))
        XCTAssertEqual(m.reason, .calibrating)
        XCTAssertEqual(m.nightsLeft, 3)
    }

    func testSamplesBuild() {
        XCTAssertNil(Samples.awaiting.recovery.value)
        XCTAssertEqual(Samples.awaiting.strain.value, 0.8)
        XCTAssertEqual(Samples.calibrating.recovery.nightsLeft, 3)
        XCTAssertTrue(Samples.provisional.recovery.provisional)
        XCTAssertNil(Samples.empty.strainTarget)
        XCTAssertTrue(Samples.empty.recoveryWeek.allSatisfy { $0.value == nil })
    }

    func testSnapshotRoundTrips() throws {
        let data = try JSONEncoder().encode(Samples.Snapshots.normal)
        let back = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
        XCTAssertEqual(back.link, .ok)
        XCTAssertEqual(back.summary?.recovery.value, 72)
    }

    func testDeepLinkRoundTripsEveryAllowedPath() {
        for path in DeepLink.paths {
            let url = DeepLink.url(path)
            XCTAssertEqual(url.scheme, "zortbit")
            XCTAssertEqual(DeepLink.path(from: url), path, url.absoluteString)
        }
        XCTAssertEqual(DeepLink.url("/recovery").absoluteString, "zortbit://open?path=/recovery")
    }

    func testDeepLinkRejectsOthers() {
        let rejected = [
            "zortbit://open?path=/admin",
            "zortbit://open?path=/recovery/../admin",
            "zortbit://open",
            "zortbit://other?path=/recovery",
            "https://open?path=/recovery",
            "otherapp://open?path=/recovery",
            "zortbit://open?path=https://evil.example/",
        ]
        for s in rejected {
            XCTAssertNil(DeepLink.path(from: URL(string: s)!), s)
        }
    }
}
