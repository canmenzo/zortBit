import SwiftUI
import WidgetKit
import XCTest
@testable import WidgetModel
@testable import WidgetUI

@MainActor
final class StatesTests: XCTestCase {
    override func tearDown() {
        Probe.formatted = nil
        Probe.frame = nil
    }

    private var pairs: [(WidgetKind, WidgetFamily)] {
        WidgetKind.allCases.flatMap { kind in kind.families.map { (kind, $0) } }
    }

    func testEveryReasonAndLinkStateHasCopy() {
        for code in ReasonCode.allCases where code != .no_data {
            XCTAssertNotNil(Copy.reason(code, nightsLeft: nil), code.rawValue)
            XCTAssertNotNil(Copy.reason(code, nightsLeft: 2), code.rawValue)
            XCTAssertNotNil(Copy.reasonShort(code, nightsLeft: 2), code.rawValue)
        }
        XCTAssertNil(Copy.reason(.no_data, nightsLeft: nil), "no_data has no status line")
        XCTAssertEqual(Copy.reason(.calibrating, nightsLeft: 3), "Kalibrasyon: 3 gece kaldı")

        let ok = Model(Samples.Snapshots.normal)
        XCTAssertNil(ok.status())
        XCTAssertEqual(ok.synced, "Eşitlendi 14:35")
        for snap in [Samples.Snapshots.stale, Samples.Snapshots.unreachable, Samples.Snapshots.unreachableNoCache, Samples.Snapshots.signedOut] {
            let status = Model(snap).status()
            XCTAssertNotNil(status, snap.link.rawValue)
            XCTAssertFalse(status?.text.isEmpty ?? true, snap.link.rawValue)
        }
        for state in [LinkState.stale, .unreachable, .signedOut] { XCTAssertNotNil(Copy.link(state), state.rawValue) }
    }

    private func formatted(_ snap: WidgetSnapshot) -> [String: [String]] {
        var out: [String: [String]] = [:]
        for (kind, family) in pairs {
            var seen: [String] = []
            Probe.formatted = { seen.append($0) }
            snapshot(Framed(kind: kind, family: family, snapshot: snap), size: widgetSize(family), name: "B6-null-\(kind.rawValue)-\(family)-\(snap.link.rawValue)")
            out["\(kind.rawValue)/\(family)"] = seen
        }
        return out
    }

    func testNoSummaryRendersNoDigits() {
        for snap in [Samples.Snapshots.signedOut, Samples.Snapshots.unreachableNoCache] {
            for (widget, strings) in formatted(snap) {
                if snap.link != .signedOut || !widget.hasSuffix("accessoryInline") { XCTAssertFalse(strings.isEmpty, widget) }
                for s in strings { XCTAssertNil(s.rangeOfCharacter(from: .decimalDigits), "\(widget) printed \(s)") }
            }
        }
    }

    func testAllNullMetricsRenderNoDigitsBeyondTheSyncTime() {
        let allowed: Set<String> = ["14:35", "Sal 15 Ara"]
        for (widget, strings) in formatted(Samples.Snapshots.empty) {
            for s in strings where s.rangeOfCharacter(from: .decimalDigits) != nil {
                XCTAssertTrue(allowed.contains(s), "\(widget) printed \(s)")
            }
        }
    }

    private func frames(_ kind: WidgetKind, _ family: WidgetFamily, _ snap: WidgetSnapshot) -> (Set<String>, CGSize?) {
        var seen = Set<String>()
        Probe.frame = { name, r in
            seen.insert("\(name) \(Int(r.minX.rounded())),\(Int(r.minY.rounded())) \(Int(r.width.rounded()))x\(Int(r.height.rounded()))")
        }
        let image = snapshot(Framed(kind: kind, family: family, snapshot: snap), size: widgetSize(family), name: "B6-frames-\(kind.rawValue)-\(family)-\(snap.link.rawValue)")
        Probe.frame = nil
        return (seen, image.map { CGSize(width: $0.width, height: $0.height) })
    }

    func testLayoutDoesNotMoveWhenValuesAreMissing() {
        for (kind, family) in pairs {
            let (normal, normalSize) = frames(kind, family, Samples.Snapshots.normal)
            for snap in [Samples.Snapshots.empty, Samples.Snapshots.signedOut] {
                let (other, otherSize) = frames(kind, family, snap)
                XCTAssertEqual(normalSize, otherSize, "\(kind) \(family)")
                XCTAssertEqual(normal, other, "\(kind) \(family) \(snap.link)")
            }
        }
    }

    func testPlaceholderAndProvisional() {
        for family in [WidgetFamily.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular] {
            let kinds = WidgetKind.allCases.filter { $0.families.contains(family) }
            let row = HStack(spacing: 12) {
                ForEach(kinds, id: \.self) { kind in
                    Framed(kind: kind, family: family, snapshot: Samples.Snapshots.normal).redacted(reason: .placeholder)
                }
                ForEach(kinds, id: \.self) { kind in
                    Framed(kind: kind, family: family, snapshot: Samples.Snapshots.provisional)
                }
            }
            .padding(12)
            .background(Color(hex: 0x2B3B45))
            let size = widgetSize(family)
            snapshot(row, size: CGSize(width: CGFloat(kinds.count * 2) * (size.width + 12) + 12, height: size.height + 24), name: "B6-placeholder-provisional-\(family)")
        }
    }
}
