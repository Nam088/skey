import XCTest
@testable import SKey

final class SearchRankingTests: XCTestCase {
    private func makeItem(text: String) -> ClipboardItem {
        ClipboardItem(
            contentType: .plainText,
            contentHash: UUID().uuidString,
            textContent: text,
            hasFullPayload: true,
            previewText: text,
            capturedAt: Date()
        )
    }

    func testExactSubstringAndVietnameseDiacriticFoldedMatching() {
        let ranking = SearchRanking()
        let vietnameseItem = makeItem(text: "Hợp đồng Tiếng Việt")
        let unrelatedItem = makeItem(text: "Quick brown fox")
        let items = [unrelatedItem, vietnameseItem]

        let foldedQuery = ClipboardItem.vietnameseFold("tieng viet")
        let results = ranking.rank(items, matchingNormalized: foldedQuery, original: "tieng viet", fuzzy: false)
        XCTAssertEqual(results.map(\.id), [vietnameseItem.id])

        let dStrokeQuery = ClipboardItem.vietnameseFold("hop dong")
        let dStrokeResults = ranking.rank(items, matchingNormalized: dStrokeQuery, original: "hop dong", fuzzy: false)
        XCTAssertEqual(dStrokeResults.map(\.id), [vietnameseItem.id])
    }

    func testFuzzyModeMatchesNonContiguousSubsequence() {
        let ranking = SearchRanking()
        let target = makeItem(text: "SKey Viet Nam")
        let other = makeItem(text: "Unrelated entry")

        let normalized = ClipboardItem.vietnameseFold("skvn")
        let results = ranking.rank([other, target], matchingNormalized: normalized, original: "skvn", fuzzy: true)
        XCTAssertEqual(results.map(\.id), [target.id])
    }

    func testExactModeRejectsNonContiguousSubsequenceButMatchesContiguousSubstring() {
        let ranking = SearchRanking()
        let target = makeItem(text: "SKey Viet Nam")

        let subsequenceQuery = ClipboardItem.vietnameseFold("skvn")
        let subsequenceResults = ranking.rank([target], matchingNormalized: subsequenceQuery, original: "skvn", fuzzy: false)
        XCTAssertTrue(subsequenceResults.isEmpty, "Exact mode must reject non-contiguous subsequence 'skvn'")

        let contiguousQuery = ClipboardItem.vietnameseFold("viet nam")
        let contiguousResults = ranking.rank([target], matchingNormalized: contiguousQuery, original: "viet nam", fuzzy: false)
        XCTAssertEqual(contiguousResults.map(\.id), [target.id])
    }
}
