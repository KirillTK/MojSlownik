import XCTest
@testable import Remember

final class FeedbackDraftTests: XCTestCase {
    func testClampsToScalarLimit() {
        var draft = FeedbackDraft()
        draft.setMessage(String(repeating: "a", count: 2500))
        XCTAssertEqual(draft.messageLength, 2000)
        draft.setMessage(String(repeating: "я", count: 2000))
        XCTAssertEqual(draft.messageLength, 2000, "exactly at the limit is kept")
    }

    func testLengthIsUnicodeScalarCountForTrickyText() {
        let samples = ["abc", "кот", "\u{1F1F5}\u{1F1F1}", "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}", "e\u{301}"]
        for text in samples {
            var draft = FeedbackDraft()
            draft.setMessage(text)
            XCTAssertEqual(draft.messageLength, text.unicodeScalars.count, text)
        }
        XCTAssertEqual([2, 5, 2], ["\u{1F1F5}\u{1F1F1}", "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}", "e\u{301}"]
            .map { $0.unicodeScalars.count })
    }

    func testClampNeverSplitsACharacterNorExceedsLimit() {
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"  // 5 scalars, one Character
        let flag = "\u{1F1F5}\u{1F1F1}"
        let accent = "e\u{301}"
        for unit in [family, flag, accent, "ж"] {
            let clamped = FeedbackDraft.clamp(String(repeating: unit, count: 1200))
            XCTAssertLessThanOrEqual(clamped.unicodeScalars.count, FeedbackLimits.maxMessage, unit)
            XCTAssertEqual(clamped.count * unit.unicodeScalars.count, clamped.unicodeScalars.count,
                           "only whole characters are kept: \(unit)")
        }
        XCTAssertEqual(FeedbackDraft.clamp(String(repeating: family, count: 500)).unicodeScalars.count, 2000)
        XCTAssertEqual(FeedbackDraft.clamp(String(repeating: family, count: 401)).unicodeScalars.count, 2000)
        XCTAssertEqual(FeedbackDraft.clamp(String(repeating: flag, count: 1001)).unicodeScalars.count, 2000)
    }

    func testCanSendNeedsNonBlankText() {
        var draft = FeedbackDraft()
        XCTAssertFalse(draft.canSend)
        draft.setMessage("  \n\t ")
        XCTAssertFalse(draft.canSend)
        draft.setMessage(" hi ")
        XCTAssertTrue(draft.canSend)
    }

    func testImageLimit() {
        var draft = FeedbackDraft()
        for _ in 0..<5 { XCTAssertEqual(draft.add(FeedbackFixtures.image()), .added) }
        XCTAssertEqual(draft.add(FeedbackFixtures.image()), .overLimit)
        XCTAssertEqual(draft.remainingImages, 0)
        XCTAssertEqual(draft.remainingVideos, 1)
    }

    func testVideoLimitAndSize() {
        var draft = FeedbackDraft()
        XCTAssertEqual(draft.add(FeedbackFixtures.video(byteCount: FeedbackLimits.maxVideoBytes + 1)), .videoTooLarge)
        XCTAssertEqual(draft.attachments.count, 0)
        XCTAssertEqual(draft.add(FeedbackFixtures.video(byteCount: FeedbackLimits.maxVideoBytes)), .added)
        XCTAssertEqual(draft.add(FeedbackFixtures.video()), .overLimit)
        XCTAssertEqual(draft.attachments.count, 1)
    }

    func testRemoveFreesSlotAndSlotsAreRenumbered() throws {
        var draft = FeedbackDraft()
        let first = FeedbackFixtures.image(1), second = FeedbackFixtures.image(2), third = FeedbackFixtures.image(3)
        _ = draft.add(first)
        _ = draft.add(FeedbackFixtures.video())
        _ = draft.add(second)
        _ = draft.add(third)
        XCTAssertEqual(draft.slots().map(\.slot), [1, 2, 3, 6])
        XCTAssertNotNil(draft.remove(id: first.id))
        XCTAssertEqual(draft.slots().map(\.slot), [1, 2, 6])
        XCTAssertEqual(draft.slots().first?.attachment.id, second.id)
        XCTAssertNil(draft.remove(id: first.id))
        for _ in 0..<3 { _ = draft.add(FeedbackFixtures.image()) }
        XCTAssertEqual(draft.remainingImages, 0)
        XCTAssertNotNil(draft.remove(id: second.id))
        XCTAssertEqual(draft.add(FeedbackFixtures.image()), .added)
    }
}
