import XCTest
@testable import Remember

final class SupabaseFeedbackBackendTests: XCTestCase {
    func testClassifyStorage() {
        XCTAssertEqual(SupabaseFeedbackBackend.classifyStorage(statusCode: "409", message: "x"), .alreadyExists)
        XCTAssertEqual(SupabaseFeedbackBackend.classifyStorage(statusCode: nil, message: "The resource already exists"),
                       .alreadyExists)
        XCTAssertEqual(SupabaseFeedbackBackend.classifyStorage(statusCode: "abc", message: "Duplicate"), .alreadyExists)
        for status in ["400", "413", "500"] {
            XCTAssertNil(SupabaseFeedbackBackend.classifyStorage(statusCode: status, message: "boom"), status)
        }
        XCTAssertNil(SupabaseFeedbackBackend.classifyStorage(statusCode: nil, message: nil))
        XCTAssertNil(SupabaseFeedbackBackend.classifyStorage(statusCode: "abc", message: "neutral"))
    }

    func testClassifyPostgrest() {
        XCTAssertEqual(SupabaseFeedbackBackend.classifyPostgrest(code: "23514"), .rejected)
        XCTAssertEqual(SupabaseFeedbackBackend.classifyPostgrest(code: "23505"), .alreadyCreated)
        XCTAssertNil(SupabaseFeedbackBackend.classifyPostgrest(code: "P0001"),
                     "a stored-object count mismatch from the completion trigger is retryable")
        XCTAssertNil(SupabaseFeedbackBackend.classifyPostgrest(code: "42501"))
        XCTAssertNil(SupabaseFeedbackBackend.classifyPostgrest(code: nil))
    }

    @MainActor
    func testInsertBodyHasOnlyClientOwnedKeys() throws {
        let row = FeedbackRow(id: UUID(), category: "bug", message: "hello", context: FeedbackFixtures.context,
                              attachmentCount: 2)
        let body = try SupabaseFeedbackBackend.requestBody(row)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["id", "category", "message", "context", "attachment_count"])
        XCTAssertEqual(object["attachment_count"] as? Int, 2)
    }

    func testObjectPathMatchesTheStoragePolicy() throws {
        let user = UUID(), feedback = UUID()
        let pattern = #"^[0-9a-f-]{36}/[0-9a-f-]{36}/([1-5]\.jpg|6\.(mp4|mov))$"#
        let slots: [(Int, String)] = [(1, "jpg"), (5, "jpg"), (6, "mp4"), (6, "mov")]
        for (slot, ext) in slots {
            let upload = FeedbackUpload(feedbackID: feedback, slot: slot, payload: .data(Data()),
                                        mimeType: "x", fileExtension: ext)
            let path = upload.objectPath(userID: user)
            XCTAssertNotNil(path.range(of: pattern, options: .regularExpression), path)
            XCTAssertEqual(path, path.lowercased())
            XCTAssertTrue(path.hasPrefix(user.uuidString.lowercased() + "/" + feedback.uuidString.lowercased() + "/"))
        }
    }
}
