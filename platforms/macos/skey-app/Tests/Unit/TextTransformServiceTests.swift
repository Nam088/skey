import XCTest
@testable import SKey

final class TextTransformServiceTests: XCTestCase {
    func testVniWindowsToUnicodeConversion() {
        let service = TextTransformService.shared
        // "baét caù" should convert to "bắt cá"
        let converted = service.vniToUnicode("baét caù")
        XCTAssertEqual(converted, "bắt cá", "aé must convert to ắ, and aù must convert to á without collision")
    }

    func testUnicodeToVniWindowsConversion() {
        let service = TextTransformService.shared
        // "bắt cá" should convert to "baét caù"
        let converted = service.unicodeToVni("bắt cá")
        XCTAssertEqual(converted, "baét caù", "ắ must convert to aé without corrupting to aù")
    }

    func testTcvn3RoundTripIncludingHornedUAndY() {
        let service = TextTransformService.shared
        let original = "ư ừ ứ ử ữ ự ỳ ý ỷ ỹ ỵ"
        let tcvn3 = service.unicodeToTcvn3(original)
        XCTAssertNotEqual(tcvn3, original, "TCVN3 conversion must transform ư/y vowels")
        XCTAssertEqual(service.tcvn3ToUnicode(tcvn3), original)
    }

    func testVniRoundTripIncludingTonelessVowels() {
        let service = TextTransformService.shared
        let original = "tư mơ ăn tâm tên cô"
        let vni = service.unicodeToVni(original)
        XCTAssertNotEqual(vni, original, "VNI conversion must transform toneless ă, â, ê, ô, ơ, ư")
        XCTAssertEqual(service.vniToUnicode(vni), original)
    }
}
