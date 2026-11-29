import XCTest

/// The word catalog: Today's day-1 plan, intro cards, Learn, "I already know this" with undo, the
/// Sets folders and the topics (Account row and wizard step). Runs on the deterministic `sample`
/// catalog (seven pl ← ru concepts); every other E2E class keeps the default `none`.
final class CatalogFlowTests: E2ETestCase {
    @MainActor
    private func tap(_ id: String) {
        let row = element(id)
        waitForHittable(row)
        row.tap()
    }

    /// The intro card announces its term in its label.
    @MainActor
    private func waitForIntro(containing term: String, file: StaticString = #filePath, line: UInt = #line) {
        let card = element("catalogIntroCard")
        XCTAssertTrue(card.waitForExistence(timeout: Self.defaultTimeout), "Intro card did not appear",
                      file: file, line: line)
        waitFor(card, "label CONTAINS '\(term)'", "Intro card label is '\(card.label)', expected '\(term)'",
                file: file, line: line)
    }

    @MainActor
    func testDayOneWithCatalogShowsNewWordsPlan() {
        launch(.catalogStart, catalog: .sample)
        waitForToday()
        waitForLabel(element("todaySplitNew"), equals: "5 новых")
        XCTAssertFalse(element("todayEmptyTitle").exists, "a pair with a catalog has a plan on day 1")
        let start = element("practiceStartButton")
        waitForEnabled(start)
        XCTAssertEqual(start.label, "Начать")
    }

    @MainActor
    func testLearnAddsWordToTopicSet() {
        launch(.catalogStart, catalog: .sample)
        waitForToday()
        tap("practiceStartButton")
        waitForIntro(containing: "woda")
        tap("catalogLearnButton")
        waitForIntro(containing: "dom")

        goBack()
        waitForDictionary()
        tap("folderPickerButton")
        let set = element("folderOption-set-a1.food")
        waitForHittable(set)
        set.tap()
        waitForLabel(element("folderPickerButton"), equals: "Папка: A1 · Еда и напитки")
        XCTAssertTrue(app.staticTexts["woda"].waitForExistence(timeout: Self.defaultTimeout),
                      "the learned word is listed in its set folder")
        XCTAssertFalse(app.staticTexts["dom"].exists, "a word that was not learned is not in the set")
    }

    @MainActor
    func testIKnowItUndoRestoresTheCard() {
        launch(.catalogStart, catalog: .sample, undoSeconds: Self.catalogUndoSeconds)
        waitForToday()
        tap("practiceStartButton")
        waitForIntro(containing: "woda")
        tap("catalogKnownButton")
        XCTAssertTrue(element("catalogUndoBanner").waitForExistence(timeout: Self.defaultTimeout),
                      "the undo banner appears")
        waitForIntro(containing: "dom")
        tap("catalogUndoButton")
        XCTAssertTrue(element("catalogUndoBanner").wait(for: \.exists, toEqual: false, timeout: Self.defaultTimeout),
                      "the banner disappears after Undo")
        waitForIntro(containing: "woda")
    }

    @MainActor
    func testIKnowItCommitsWhenLeavingTheSession() {
        launch(.catalogStart, catalog: .sample, undoSeconds: Self.catalogUndoSeconds)
        waitForToday()
        tap("practiceStartButton")
        waitForIntro(containing: "woda")
        tap("catalogKnownButton")
        XCTAssertTrue(element("catalogUndoBanner").waitForExistence(timeout: Self.defaultTimeout),
                      "the undo banner appears")
        goBack()
        waitForDictionary()
        XCTAssertTrue(app.staticTexts["woda"].waitForExistence(timeout: Self.defaultTimeout),
                      "leaving the session commits the known word")
    }

    @MainActor
    func testAccountTopicsRowSavesSelection() {
        launch(.catalogStart, catalog: .sample)
        waitForToday()
        openAccount()
        waitForValue(element("studyPlanTopics"), equals: "Все темы")
        tap("studyPlanTopics")
        tap("catalogTopic-home")
        waitForHittable(element("catalogTopic-home"))
        XCTAssertTrue(element("catalogTopic-home").wait(for: \.isSelected, toEqual: true,
                                                        timeout: Self.defaultTimeout),
                      "the tapped topic is selected")
        goBack()
        waitForValue(element("studyPlanTopics"), equals: "Дом")
    }

    @MainActor
    func testWizardShowsTopicsStepForPairWithCatalog() {
        launch(.freshInstall, catalog: .sample)
        tap("wizardContinueWithoutAccount")
        tap("wizardNextButton")
        tap("wizardTranslationNextButton")
        XCTAssertTrue(kicker("Шаг 4 из 5").waitForExistence(timeout: Self.defaultTimeout), "topics is step 4 of 5")
        tap("catalogTopic-food")
        tap("wizardTopicsNextButton")
        XCTAssertTrue(kicker("Шаг 5 из 5").waitForExistence(timeout: Self.defaultTimeout), "daily load is step 5 of 5")
        tap("wizardStartButton")
        waitForToday()
        openAccount()
        waitForValue(element("studyPlanTopics"), equals: "Еда и напитки")
    }
}
