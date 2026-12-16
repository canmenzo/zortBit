import XCTest
import WidgetKit
import WidgetModel
@testable import WidgetUI

final class WidgetUITests: XCTestCase {
    func testFamiliesMatchThePlan() {
        XCTAssertEqual(WidgetKind.allCases.reduce(0) { $0 + $1.families.count }, 19)
        for kind in WidgetKind.allCases {
            XCTAssertFalse(kind.displayName.isEmpty)
            XCTAssertFalse(kind.blurb.isEmpty)
        }
    }
}
