import XCTest

/// Account › Support › Feedback with the network-free backend. Picking from the real Photos picker runs
/// out of process and is a manual device check; the attach-limit scenario uses the `fullImages` fixture.
/// Every test launches in English so visible-text assertions use the English strings.
final class FeedbackFlowTests: E2ETestCase {
    private let defaultHint = "Up to 5 screenshots and 1 video up to 5 MB"
    private let fullHint = "Screenshots: 5 of 5. You can add 1 video"

    @MainActor
    private func openFeedback() {
        let button = app.navigationBars.buttons["accountButton"]
        waitForHittable(button)
        button.tap()
        let row = element("supportFeedbackRow")
        XCTAssertTrue(row.waitForExistence(timeout: Self.defaultTimeout), "Support row did not appear")
        scrollTo(row)
        row.tap()
        XCTAssertTrue(app.navigationBars["Feedback"].waitForExistence(timeout: Self.defaultTimeout),
                      "Feedback sheet did not open")
    }

    @MainActor
    private func typeMessage(_ text: String) {
        let message = element("feedbackMessage")
        waitForHittable(message)
        message.tap()
        message.typeText(text)
    }

    @MainActor
    func testSignInFromFeedbackKeepsSheetOpen() {
        launch(.empty, language: .english)
        openFeedback()
        XCTAssertTrue(element("feedbackSignIn").waitForExistence(timeout: Self.defaultTimeout))
        // Scoped to the Feedback sheet: the signed-out Account sheet underneath has the same buttons.
        let apple = element("feedbackSignedOut").buttons["signIn.apple"]
        waitForHittable(apple)
        apple.tap()
        XCTAssertTrue(element("feedbackSend").waitForExistence(timeout: Self.defaultTimeout),
                      "the form replaces the sign-in state")
        XCTAssertTrue(app.navigationBars["Feedback"].exists, "the sheet stays open after signing in")
    }

    @MainActor
    func testSendFeedbackShowsThanks() {
        launch(.empty, auth: .signedIn, language: .english)
        openFeedback()
        let send = element("feedbackSend")
        waitForHittable(send)
        XCTAssertFalse(send.isEnabled, "Send waits for text")

        let idea = element("feedbackCategory_idea")
        waitForHittable(idea)
        idea.tap()
        typeMessage("Hello")
        waitForLabel(element("feedbackCounter"), equals: "5 / 2,000")  // the counter groups digits (en_US)
        waitForEnabled(send)
        send.tap()

        XCTAssertTrue(element("feedbackThanks").waitForExistence(timeout: Self.defaultTimeout))
        let done = element("feedbackDone")
        waitForHittable(done)
        done.tap()
        XCTAssertTrue(app.navigationBars["Feedback"].waitForNonExistence(timeout: Self.defaultTimeout),
                      "Done closes the sheet")
    }

    @MainActor
    func testFullScreenshotsShowLimitAndRemoveFreesSlot() {
        launch(.empty, auth: .signedIn, language: .english, feedback: .fullImages)
        openFeedback()
        let hint = element("feedbackLimitHint")
        waitForLabel(hint, equals: fullHint)
        let add = element("feedbackAddAttachment")
        XCTAssertTrue(add.exists, "one slot is left for a video")
        XCTAssertTrue(add.isHittable)
        XCTAssertGreaterThanOrEqual(add.frame.width, 44)

        let remove = element("feedbackRemoveAttachment")
        waitForHittable(remove)
        remove.tap()
        waitForLabel(element("feedbackLimitHint"), equals: defaultHint)
    }

    @MainActor
    func testFailedSendKeepsDraftAndRetrySends() {
        launch(.empty, auth: .signedIn, language: .english, feedback: .failsOnce)
        openFeedback()
        typeMessage("Hello")
        let send = element("feedbackSend")
        waitForEnabled(send)
        send.tap()

        XCTAssertTrue(element("feedbackFailure").waitForExistence(timeout: Self.defaultTimeout))
        waitForValue(element("feedbackMessage"), equals: "Hello")
        waitForLabel(send, equals: "Retry")
        send.tap()
        XCTAssertTrue(element("feedbackThanks").waitForExistence(timeout: Self.defaultTimeout))
    }
}
