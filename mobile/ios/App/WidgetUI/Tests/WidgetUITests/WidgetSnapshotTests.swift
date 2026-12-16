import SwiftUI
import WidgetKit
import XCTest
@testable import WidgetModel
@testable import WidgetUI

@MainActor
final class WidgetSnapshotTests: XCTestCase {
    func testSmall() {
        renderSheet(.systemSmall, kinds: [.recovery, .strain, .energy, .sleep, .stress, .planner], name: "B3-small")
    }
}

@MainActor
final class WidgetMediumLargeSnapshotTests: XCTestCase {
    func testMedium() {
        renderSheet(.systemMedium, kinds: [.today, .energy, .planner, .recovery], name: "B4-medium")
    }

    func testLarge() {
        renderSheet(.systemLarge, kinds: [.today], name: "B4-large")
    }

    func testEveryLinkDestinationIsAllowed() {
        for dest in Dest.allCases { XCTAssertTrue(DeepLink.paths.contains(dest.rawValue), dest.rawValue) }
        for kind in WidgetKind.allCases {
            XCTAssertNotNil(DeepLink.path(from: Model(Samples.Snapshots.normal).url(Dest.of(kind))))
        }
        XCTAssertEqual(Model(Samples.Snapshots.signedOut).url(.recovery), DeepLink.url("/"))
    }
}

@MainActor
final class LockSnapshotTests: XCTestCase {
    private let backdrop = LinearGradient(colors: [Color(hex: 0x2B3B45), Color(hex: 0x1A252C), Color(hex: 0x101518)], startPoint: .topLeading, endPoint: .bottomTrailing)

    func testLock() {
        renderSheet(.accessoryCircular, kinds: [.recovery, .strain, .energy], name: "B5-circular", backdrop: backdrop)
        renderSheet(.accessoryRectangular, kinds: [.today, .planner, .pulseAge], name: "B5-rectangular", backdrop: backdrop)
        renderSheet(.accessoryInline, kinds: [.today, .planner], name: "B5-inline", backdrop: backdrop)
    }

    func testInlineStrings() {
        let expected: [String: (today: String, planner: String)] = [
            "normal": ("Recovery 72% · Strain 9.4", "Bedtime 23:15"),
            "awaiting": ("Recovery -- · Strain 0.8", "Bedtime --"),
            "calibrating": ("Recovery -- · Strain 6.2", "Bedtime 23:15"),
            "stale": ("Recovery 72% · Strain 9.4", "Bedtime 23:15"),
            "unreachable": ("Recovery 72% · Strain 9.4", "Bedtime 23:15"),
            "signedOut": ("Not signed in", "Not signed in"),
        ]
        for (name, snap) in states {
            let m = Model(snap)
            XCTAssertEqual(Inline.text(.today, m), expected[name]?.today, name)
            XCTAssertEqual(Inline.text(.planner, m), expected[name]?.planner, name)
        }
        let empty = Model(Samples.Snapshots.unreachableNoCache)
        XCTAssertEqual(Inline.text(.today, empty), "Recovery -- · Strain --")
        XCTAssertEqual(Inline.text(.planner, empty), "Bedtime --")
    }
}
