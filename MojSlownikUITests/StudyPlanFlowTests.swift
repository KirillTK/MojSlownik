import XCTest

/// The study plan: the Today plan-driven day card, the Account "Per day" row and the plan-driven hero.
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
        let sheet = app.navigationBars["Аккаунт"]
        waitForHittable(button)
        button.tap()
        // Right after a tab switch the first tap can be swallowed on a slow CI simulator; tap once more.
        if !sheet.waitForExistence(timeout: 5), button.isHittable { button.tap() }
        XCTAssertTrue(sheet.waitForExistence(timeout: 10))
    }

    @MainActor
    func testWorkspaceWithoutStoredPlanUsesTheTenMinuteDefault() {
        launch(.basicVocabulary, auth: .signedOut)
        openTab("Сегодня")
        XCTAssertTrue(element("practiceStartButton").waitForExistence(timeout: 10))
        XCTAssertFalse(element("planCard").exists, "there is no plan card any more")
        openAccount()
        waitForValue(element("studyPlanPerDay"), equals: "10 мин · 10 слов")
        tapRow("studyPlanPerDay")
        let typical = element("dailyLoad-10")
        waitForHittable(typical)
        XCTAssertTrue(typical.isSelected, "10 minutes is the effective plan")
        tapRow("dailyLoad-5")
        XCTAssertTrue(element("dailyLoad-5").isSelected)
        let back = app.navigationBars.buttons.firstMatch
        waitForHittable(back)
        back.tap()
        waitForValue(element("studyPlanPerDay"), equals: "5 мин · 5 слов")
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
        openTab("Сегодня")
        let progress = element("todayProgress")
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        XCTAssertTrue(((progress.value as? String) ?? "").hasPrefix("0 из 6"), "\(progress.value ?? "nil")")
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
        waitForLabel(element("todayStatus"), equals: "Выполнен")
        waitForLabel(element("todaySplitReviews"), equals: "1 повторение")
        waitForLabel(element("todaySplitNew"), equals: "5 новых")
        waitForLabel(element("practiceStartButton"), equals: "Учить ещё")
        tapRow("practiceStartButton")
        waitForValue(element("sessionProgress"), equals: "Ответов: 0 из 1")
    }
}
