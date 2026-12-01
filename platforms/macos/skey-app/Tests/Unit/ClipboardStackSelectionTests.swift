import XCTest
@testable import SKey

final class ClipboardStackSelectionTests: XCTestCase {
    func testRangeIncludesBothFirstAndLastItems() {
        let items = [1, 2, 3, 4, 5]

        XCTAssertEqual(ClipboardStackSelection.inclusiveRange(in: items, from: 1, to: 5), [1, 2, 3, 4, 5])
    }

    func testReverseRangeKeepsDisplayOrderAndBothEndpoints() {
        let items = [1, 2, 3, 4, 5]

        XCTAssertEqual(ClipboardStackSelection.inclusiveRange(in: items, from: 5, to: 1), [1, 2, 3, 4, 5])
    }

    func testMissingAnchorOrTargetReturnsNoRange() {
        let items = [1, 2, 3]

        XCTAssertNil(ClipboardStackSelection.inclusiveRange(in: items, from: 0, to: 3))
    }
}
