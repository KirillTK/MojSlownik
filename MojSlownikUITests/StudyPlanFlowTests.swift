import XCTest

/// The study plan: the Practice card and sheet, the Account "Per day" row and the plan-driven hero.
final class StudyPlanFlowTests: E2ETestCase {
    @MainActor
    private func tapRow(_ id: String) {
        let row = element(id)
        waitForHittable(row)
        row.tap()
    }

    @MainActor
    private func openAccount() {
        let button = app.navigationBars.buttons["accountButton"]
        waitForHittable(button)
        button.tap()
        XCTAssertTrue(app.navigationBars["Аккаунт"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testPlanCardSetsPlanAndDisappears() {
        launch(.basicVocabulary)
        openTab("Практика")
        XCTAssertTrue(element("planCard").waitForExistence(timeout: 10))
        tapRow("planCardSetUp")
        let typical = element("dailyLoad-10")
        waitForHittable(typical)
        XCTAssertTrue(typical.isSelected, "10 minutes is preselected")
        tapRow("dailyLoad-30")
        tapRow("studyPlanSaveButton")
        let gone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: gone, evaluatedWith: element("planCard"))], timeout: 10)
        openAccount()
        waitForValue(element("studyPlanPerDay"), equals: "30 мин · 30 слов")
    }

    @MainActor
    func testPlanCardDismissHidesIt() {
        launch(.basicVocabulary)
        openTab("Практика")
        tapRow("planCardDismiss")
        let gone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: gone, evaluatedWith: element("planCard"))], timeout: 10)
        openTab("Словарь")
        waitForDictionary()
        openTab("Практика")
        XCTAssertTrue(element("practiceStartButton").waitForExistence(timeout: 10))
        XCTAssertFalse(element("planCard").exists, "still hidden for this launch")
    }

    @MainActor
    func testAccountPerDayRowSignedOut() {
        launch(.basicVocabulary, auth: .signedOut)
        openTab("Практика")
        openAccount()
        waitForValue(element("studyPlanPerDay"), equals: "Не задано")
        tapRow("studyPlanPerDay")
        tapRow("dailyLoad-5")
        XCTAssertTrue(element("dailyLoad-5").isSelected)
        let back = app.navigationBars.buttons.firstMatch
        waitForHittable(back)
        back.tap()
        waitForValue(element("studyPlanPerDay"), equals: "5 мин · 5 слов")
        let done = app.buttons["Готово"]
        waitForHittable(done)
        done.tap()
        let gone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: gone, evaluatedWith: element("planCard"))], timeout: 10)
    }

    @MainActor
    func testAccountPerDayRowSignedIn() {
        launch(.basicVocabulary, auth: .signedIn)
        waitForDictionary()
        openAccount()
        let card = element("accountCard")
        let row = element("studyPlanPerDay")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertLessThan(card.frame.maxY, row.frame.minY, "the plan sits after the account card")
        if element("syncStatus").exists {
            XCTAssertLessThan(row.frame.maxY, element("syncStatus").frame.minY, "and before the sync card")
        }
        tapRow("studyPlanPerDay")
        tapRow("dailyLoad-10")
        let back = app.navigationBars.buttons.firstMatch
        waitForHittable(back)
        back.tap()
        waitForValue(element("studyPlanPerDay"), equals: "10 мин · 10 слов")
    }

    @MainActor
    func testDailyPlanGoalAndKeepGoing() {
        launch(.dailyPlan)
        openTab("Практика")
        let progress = element("todayProgress")
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        XCTAssertTrue(((progress.value as? String) ?? "").hasPrefix("0 из 6"), "\(progress.value ?? "nil")")
        XCTAssertFalse(element("planCard").exists, "the workspace already has a plan")
        tapRow("practiceStartButton")
        for _ in 1...6 {
            let cards = app.descendants(matching: .any).matching(identifier: "flashcard")
            let single = NSPredicate { object, _ in (object as? XCUIElementQuery)?.count == 1 }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: single, object: cards)], timeout: 10),
                           .completed)
            waitForHittable(cards.firstMatch)
            cards.firstMatch.tap()
            let good = element("gradeButton-good")
            XCTAssertTrue(good.waitForExistence(timeout: 10))
            good.tap()
        }
        XCTAssertTrue(element("flashcardsCompleted").waitForExistence(timeout: 10))
        tapRow("backToPracticeButton")
        waitForLabel(element("practiceStartButton"), equals: "Учить ещё")
        tapRow("practiceStartButton")
        waitForValue(element("sessionProgress"), equals: "Ответов: 0 из 1")
    }
}
