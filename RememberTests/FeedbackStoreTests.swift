import XCTest
@testable import Remember

@MainActor
final class FeedbackStoreTests: XCTestCase {
    private let userID = UUID(uuidString: "00000000-0000-4000-8000-0000000000e1")!

    private func makeStore(_ backend: any FeedbackSubmitting, spy: AppLogSpy? = nil) -> FeedbackStore {
        FeedbackStore(backend: backend, logger: spy ?? AppLogSpy(), contextProvider: { FeedbackFixtures.context })
    }

    private func fill(_ store: FeedbackStore, images: Int = 0, video: Bool = false, text: String = "It crashes") {
        store.message = text
        for _ in 0..<images { store.add(.success(FeedbackFixtures.image())) }
        if video { store.add(.success(FeedbackFixtures.video())) }
    }

    func testHappyPathCreatesUploadsThenCompletes() async {
        let backend = ScriptedFeedbackBackend()
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        store.select(.idea)
        fill(store, images: 2, video: true)

        await store.send(userID: userID)

        XCTAssertEqual(store.phase, .sent(fileCount: 3))
        XCTAssertEqual(backend.createCalls, 1)
        XCTAssertEqual(backend.uploadedSlots, [1, 2, 6])
        XCTAssertEqual(backend.completeCalls, 1)
        XCTAssertEqual(backend.feedbackIDs.count, 1, "one id for every call")
        guard case .create = backend.calls.first, case .complete = backend.calls.last else {
            return XCTFail("order: create ... complete, got \(backend.calls)")
        }
        let row = backend.rows[0]
        XCTAssertEqual(row.category, "idea")
        XCTAssertEqual(row.attachmentCount, 3)
        XCTAssertEqual(spy.events, [.feedbackSent])
        XCTAssertEqual(spy.entries[0].properties, [.category: .name("idea"), .count: .int(3)])
        XCTAssertEqual(spy.loggedNames, ["idea"], "no message text, file names or paths")
    }

    func testUploadFailureKeepsDraftAndRetryUploadsOnlyMissingSlots() async {
        let backend = ScriptedFeedbackBackend()
        backend.uploadFailures[2] = ScriptedFeedbackBackend.Failure()
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        fill(store, images: 3)

        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .failed)
        XCTAssertEqual(store.draft.attachments.count, 3)
        XCTAssertEqual(store.message, "It crashes")
        XCTAssertEqual(backend.completeCalls, 0)
        XCTAssertEqual(spy.entries.last?.properties,
                       [.operation: .name("upload"), .count: .int(1), .reason: .name("transient")])

        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .sent(fileCount: 3))
        XCTAssertEqual(backend.createCalls, 1, "the row is not created again")
        XCTAssertEqual(backend.uploadedSlots, [1, 2, 2, 3], "slot 1 is not re-uploaded")
        XCTAssertEqual(backend.completeCalls, 1)
        XCTAssertEqual(backend.feedbackIDs.count, 1)
    }

    func testAlreadyExistsCountsAsUploaded() async {
        let backend = ScriptedFeedbackBackend()
        backend.uploadFailures[1] = FeedbackUploadError.alreadyExists
        let store = makeStore(backend)
        fill(store, images: 1)
        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .sent(fileCount: 1))
        XCTAssertEqual(backend.uploadedSlots, [1])
    }

    func testCompleteFailureRetryCallsOnlyComplete() async {
        let backend = ScriptedFeedbackBackend()
        backend.failComplete = ScriptedFeedbackBackend.Failure()
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        fill(store, images: 1)

        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .failed)
        XCTAssertEqual(spy.entries.last?.properties[.operation], .name("complete"))

        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .sent(fileCount: 1))
        XCTAssertEqual(backend.createCalls, 1)
        XCTAssertEqual(backend.uploadedSlots, [1])
        XCTAssertEqual(backend.completeCalls, 2)
    }

    func testCreateFailureLogsCreateOperation() async {
        let backend = ScriptedFeedbackBackend()
        backend.failCreate = ScriptedFeedbackBackend.Failure()
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        fill(store)
        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .failed)
        XCTAssertEqual(spy.events, [.feedbackFailed])
        XCTAssertEqual(spy.entries[0].level, .warning)
        XCTAssertEqual(spy.entries[0].properties[.operation], .name("create"))
        XCTAssertEqual(spy.entries[0].properties[.count], .int(0))
    }

    func testEditAfterFailureStartsAFreshSubmission() async {
        let backend = ScriptedFeedbackBackend()
        backend.failComplete = ScriptedFeedbackBackend.Failure()
        let store = makeStore(backend)
        fill(store)
        await store.send(userID: userID)
        let first = backend.feedbackIDs
        XCTAssertEqual(store.phase, .failed)

        store.message = "It crashes again"
        XCTAssertEqual(store.phase, .editing)
        await store.send(userID: userID)

        XCTAssertEqual(store.phase, .sent(fileCount: 0))
        XCTAssertEqual(backend.createCalls, 2)
        XCTAssertEqual(backend.feedbackIDs.count, 2)
        XCTAssertTrue(first.isSubset(of: backend.feedbackIDs))
    }

    func testRejectedIsNotRetryableAndAnyEditReturnsToEditing() async {
        let backend = ScriptedFeedbackBackend()
        backend.failCreate = FeedbackSendError.rejected
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        fill(store)

        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .rejected)
        XCTAssertEqual(spy.entries[0].properties[.reason], .name("rejected"))
        XCTAssertFalse(store.canSend)
        await store.send(userID: userID)
        XCTAssertEqual(backend.createCalls, 1, "no retry while rejected")

        store.select(.other)
        XCTAssertEqual(store.phase, .editing)
        XCTAssertTrue(store.canSend)
    }

    func testSendIsIgnoredForBlankTextAndWhileSending() async {
        let backend = ScriptedFeedbackBackend()
        let store = makeStore(backend)
        await store.send(userID: userID)
        XCTAssertEqual(backend.calls.count, 0)

        backend.gateUploads = true
        fill(store, images: 1)
        let sending = Task { await store.send(userID: userID) }
        await waitUntil { backend.uploadedSlots.count == 1 }
        XCTAssertTrue(store.isSending)
        XCTAssertEqual(store.phase, .sending(uploaded: 0, total: 1))
        await store.send(userID: userID)
        XCTAssertEqual(backend.createCalls, 1, "a second send while sending is ignored")
        store.message = "edited while sending"
        XCTAssertEqual(store.message, "It crashes", "the draft is locked while sending")
        backend.releaseGate()
        await sending.value
        XCTAssertEqual(store.phase, .sent(fileCount: 1))
    }

    func testSignedOutDuringSendDropsDraftAndIgnoresLateResults() async {
        let backend = ScriptedFeedbackBackend()
        backend.gateUploads = true
        let spy = AppLogSpy()
        let store = makeStore(backend, spy: spy)
        fill(store, images: 2)
        let sending = Task { await store.send(userID: userID) }
        await waitUntil { backend.uploadedSlots.count == 1 }

        store.signedOut()
        XCTAssertEqual(store.draft.attachments.count, 0)
        XCTAssertEqual(store.message, "")
        XCTAssertEqual(store.phase, .editing)

        backend.releaseGate()
        await sending.value
        XCTAssertEqual(backend.completeCalls, 0)
        XCTAssertEqual(backend.uploadedSlots, [1], "the second slot is never uploaded")
        XCTAssertEqual(store.phase, .editing)
        XCTAssertTrue(spy.entries.isEmpty, "no feedback.sent or feedback.failed after sign-out")
    }

    func testFinishAndSignedOutResetTheDraft() async {
        let store = makeStore(ScriptedFeedbackBackend())
        fill(store, images: 1)
        store.select(.translation)
        await store.send(userID: userID)
        XCTAssertEqual(store.phase, .sent(fileCount: 1))
        store.finish()
        XCTAssertEqual(store.phase, .editing)
        XCTAssertEqual(store.draft, FeedbackDraft())

        fill(store, images: 2)
        store.select(.idea)
        store.signedOut()
        XCTAssertEqual(store.draft, FeedbackDraft())
    }

    func testDraftSurvivesFirstSignInButNotAnotherAccountOrSignOut() {
        let store = makeStore(ScriptedFeedbackBackend())
        let other = UUID()
        fill(store, images: 1)
        store.accountChanged(userID)  // first sign-in (or the UI-test prefill): nothing is dropped
        XCTAssertEqual(store.draft.attachments.count, 1)
        store.accountChanged(userID)  // token refresh of the same account
        XCTAssertEqual(store.message, "It crashes")

        store.accountChanged(other)  // account A -> B
        XCTAssertEqual(store.draft, FeedbackDraft())

        fill(store)
        store.accountChanged(nil)
        XCTAssertEqual(store.draft, FeedbackDraft())
        fill(store)
        store.accountChanged(userID)  // no owner after sign-out: a first sign-in keeps the draft
        XCTAssertEqual(store.message, "It crashes")
    }

    func testAddOutcomesSetNotices() {
        let store = makeStore(ScriptedFeedbackBackend())
        store.add(.failure(.videoTooLarge))
        XCTAssertEqual(store.notice, .videoTooLarge)
        store.add(.failure(.unreadable))
        XCTAssertEqual(store.notice, .unreadable)
        for _ in 0..<5 { store.add(.success(FeedbackFixtures.image())) }
        store.add(.success(FeedbackFixtures.image()))
        XCTAssertEqual(store.notice, .overLimit)
        XCTAssertEqual(store.draft.attachments.count, 5)
        let id = store.draft.attachments[0].id
        store.remove(id)
        XCTAssertNil(store.notice)
        XCTAssertEqual(store.draft.attachments.count, 4)
    }

    func testLimitHintPickerLimitAndFilter() {
        let store = makeStore(ScriptedFeedbackBackend())
        XCTAssertEqual(store.pickerLimit, 6)
        XCTAssertEqual(store.pickerKinds, .both)
        XCTAssertEqual(String(localized: store.limitHint), "Up to 5 screenshots and 1 video up to 15 MB")
        for _ in 0..<5 { store.add(.success(FeedbackFixtures.image())) }
        XCTAssertEqual(store.pickerLimit, 1)
        XCTAssertEqual(String(localized: store.limitHint), "Screenshots: 5 of 5. You can add 1 video")
        XCTAssertEqual(store.pickerKinds, .videos)
        store.add(.success(FeedbackFixtures.video()))
        XCTAssertFalse(store.canAddMore)
        XCTAssertEqual(String(localized: store.limitHint), "Attachment limit reached")
        store.remove(store.draft.attachments[0].id)
        XCTAssertEqual(store.pickerKinds, .images)
        store.remove(store.draft.attachments.last!.id)
        XCTAssertEqual(store.pickerKinds, .both)
    }

    func testMessageIsClampedToTheScalarLimit() {
        let store = makeStore(ScriptedFeedbackBackend())
        store.message = String(repeating: "x", count: 2100)
        XCTAssertEqual(store.draft.messageLength, 2000)
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(condition())
    }
}
