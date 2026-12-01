import XCTest
@testable import SKey

final class ClipboardStoreTests: XCTestCase {
    private func item(_ id: UUID, pinned: Bool, captured: TimeInterval) -> ClipboardItem {
        ClipboardItem(
            id: id,
            contentType: .plainText,
            contentHash: id.uuidString,
            textContent: id.uuidString,
            hasFullPayload: false,
            previewText: id.uuidString,
            capturedAt: Date(timeIntervalSince1970: captured),
            isPinned: pinned
        )
    }

    func testPinOrderTopAndBottomPreservesSortOrder() {
        let first = UUID(), second = UUID(), third = UUID()
        let input = [item(first, pinned: false, captured: 3), item(second, pinned: true, captured: 2), item(third, pinned: true, captured: 1)]

        XCTAssertEqual(ClipboardStore.applyPinOrder(input, pinTo: .top).map(\.id), [second, third, first])
        XCTAssertEqual(ClipboardStore.applyPinOrder(input, pinTo: .bottom).map(\.id), [first, second, third])
    }

    func testSensitiveOTPIdentification() {
        XCTAssertTrue(ClipboardStore.isSensitiveOTP("123456"))
        XCTAssertTrue(ClipboardStore.isSensitiveOTP(" 987654 "))
        XCTAssertTrue(ClipboardStore.isSensitiveOTP("1234"))
        XCTAssertTrue(ClipboardStore.isSensitiveOTP("12345678"))

        XCTAssertFalse(ClipboardStore.isSensitiveOTP("abc123"))
        XCTAssertFalse(ClipboardStore.isSensitiveOTP("123"))
        XCTAssertFalse(ClipboardStore.isSensitiveOTP("1234567890123456"))
        XCTAssertFalse(ClipboardStore.isSensitiveOTP(nil))
        XCTAssertFalse(ClipboardStore.isSensitiveOTP(""))
    }

    private func makeIsolatedStore() -> ClipboardStore {
        ClipboardStore(
            policy: ClipboardRetentionPolicy(
                exclusionRules: [],
                ignoredTextPatterns: [],
                historyLimit: 100
            ),
            repository: InMemoryClipboardRepository(),
            sortOrderProvider: { .lastCopiedAt },
            pinPlacementProvider: { .top },
            pinnedOrderProvider: { [] },
            searchModeProvider: { "exact" },
            autoExpireOTPProvider: { false },
            onClearSystemPasteboard: {}
        )
    }

    func testIgnoreNextCopySkipsExactlyOneCapture() async throws {
        let store = makeIsolatedStore()
        await store.ignoreNextCopy()

        try await store.capture(CapturedClipboardContent(
            contentType: .plainText,
            contentHash: "hash-first",
            textContent: "first",
            payloadSizeBytes: 5
        ))
        let afterFirst = try await store.fetchHistory(matching: "")
        XCTAssertTrue(afterFirst.isEmpty, "ignoreNextCopy must skip the first captured item")

        try await store.capture(CapturedClipboardContent(
            contentType: .plainText,
            contentHash: "hash-second",
            textContent: "second",
            payloadSizeBytes: 6
        ))
        let afterSecond = try await store.fetchHistory(matching: "")
        XCTAssertEqual(afterSecond.map(\.textContent), ["second"])
    }

    func testUpdateTextContentUpdatesTextPreviewAndNormalizedSearchText() async throws {
        let store = makeIsolatedStore()
        try await store.capture(CapturedClipboardContent(
            contentType: .plainText,
            contentHash: "hash-orig",
            textContent: "Original text",
            payloadSizeBytes: 13
        ))

        let initial = try await store.fetchHistory(matching: "")
        let targetID = try XCTUnwrap(initial.first?.id)

        try await store.updateTextContent(itemID: targetID, newText: "Hợp đồng mới")

        let updated = try await store.fetchHistory(matching: "")
        XCTAssertEqual(updated.count, 1)
        XCTAssertEqual(updated.first?.textContent, "Hợp đồng mới")
        XCTAssertEqual(updated.first?.previewText, "Hợp đồng mới")
        XCTAssertTrue(updated.first?.normalizedSearchText.contains("hop dong moi") == true)
    }

    func testApplyPinOrderRespectsCustomPinnedOrder() {
        let a = UUID(), b = UUID(), c = UUID(), unpinned = UUID()
        let input = [
            item(a, pinned: true, captured: 4),
            item(b, pinned: true, captured: 3),
            item(c, pinned: true, captured: 2),
            item(unpinned, pinned: false, captured: 1)
        ]

        let customOrder = [c.uuidString, a.uuidString, b.uuidString]
        let topResult = ClipboardStore.applyPinOrder(input, pinTo: .top, pinnedOrder: customOrder)
        XCTAssertEqual(topResult.map(\.id), [c, a, b, unpinned])

        let bottomResult = ClipboardStore.applyPinOrder(input, pinTo: .bottom, pinnedOrder: customOrder)
        XCTAssertEqual(bottomResult.map(\.id), [unpinned, c, a, b])
    }

    func testFormatInvisibleCharacters() {
        XCTAssertEqual(
            ClipboardStore.formatInvisibleCharacters("  a b\tc\nd  "),
            "··a b⇥c⏎d··"
        )
        XCTAssertEqual(
            ClipboardStore.formatInvisibleCharacters("line1\r\nline2"),
            "line1⏎line2"
        )
    }
}
