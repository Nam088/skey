import XCTest
@testable import SKey

final class AppFocusObserverTests: XCTestCase {
    override func setUp() {
        super.setUp()
        AppFocusObserver.clearCaches()
    }

    override func tearDown() {
        AppFocusObserver.clearCaches()
        super.tearDown()
    }

    func testSafariWebAppAndChromiumPWAsClassifyAsWebBrowser() {
        let pwaBundleIDs = [
            "com.apple.Safari.WebApp.1234",
            "com.google.Chrome.app.abcd",
            "com.brave.Browser.app.xyz",
            "com.microsoft.edgemac.app.123"
        ]

        for bundleID in pwaBundleIDs {
            XCTAssertEqual(
                AppFocusObserver.category(for: bundleID),
                .webBrowser,
                "Expected \(bundleID) to classify as .webBrowser"
            )
        }
    }

    func testClearCachesEvictsCachedCategory() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("SKeyAppFocusObserverTests-\(UUID().uuidString)")
        let appURL = tempRoot.appendingPathComponent("Test.app")
        let resourcesURL = appURL.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resourcesURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let asarURL = resourcesURL.appendingPathComponent("app.asar")
        try Data().write(to: asarURL)

        let bundleID = "com.example.test-cache-\(UUID().uuidString)"
        XCTAssertEqual(AppFocusObserver.category(for: bundleID, bundleURL: appURL), .electronOrChat)

        // Remove app.asar; while cached, category(for:) must still return .electronOrChat.
        try FileManager.default.removeItem(at: asarURL)
        XCTAssertEqual(AppFocusObserver.category(for: bundleID, bundleURL: appURL), .electronOrChat)

        // After clearCaches(), category(for:) must re-inspect the bundle and return .nativeApp.
        AppFocusObserver.clearCaches()
        XCTAssertEqual(AppFocusObserver.category(for: bundleID, bundleURL: appURL), .nativeApp)
    }
}
