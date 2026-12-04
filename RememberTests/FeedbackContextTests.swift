import XCTest
@testable import Remember

@MainActor
final class FeedbackContextTests: XCTestCase {
    private func json(_ context: FeedbackContext) throws -> [String: Any] {
        let data = try JSONEncoder().encode(context)
        XCTAssertLessThanOrEqual(data.count, 1024)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testKeysAreExactlyTheDocumentedOnes() throws {
        let object = try json(FeedbackFixtures.context)
        XCTAssertEqual(Set(object.keys), ["app_version", "build", "os_version", "device_model", "locale",
                                          "ui_language", "pair"])
        XCTAssertEqual(object["pair"] as? [String: String], ["term": "pl", "translation": "ru"])
    }

    func testPairIsAbsentWhenNil() throws {
        let context = FeedbackContext.current(pair: nil)
        XCTAssertNil(try json(context)["pair"])
    }

    func testCurrentValuesAreAsciiAndShort() throws {
        let context = FeedbackContext.current(pair: .polishRussian, locale: Locale(identifier: "ru_RU"))
        for (key, value) in try json(context) where key != "pair" {
            let text = try XCTUnwrap(value as? String, key)
            XCTAssertFalse(text.isEmpty, key)
            XCTAssertLessThanOrEqual(text.count, 32, key)
            XCTAssertTrue(text.unicodeScalars.allSatisfy(\.isASCII), key)
        }
        XCTAssertEqual(context.locale, "ru_RU")
        XCTAssertEqual(context.pair, FeedbackContext.Pair(term: "pl", translation: "ru"))
    }

    func testSanitizeDropsNonAsciiAndTruncates() {
        XCTAssertEqual(FeedbackContext.sanitize("Привет abc"), " abc")
        XCTAssertEqual(FeedbackContext.sanitize(String(repeating: "a", count: 80)).count, 32)
        XCTAssertEqual(FeedbackContext.sanitize("a\nb"), "ab")
    }
}
