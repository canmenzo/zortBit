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
