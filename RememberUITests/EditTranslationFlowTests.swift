import XCTest

/// Editing a translation before saving (choosing an alternative is in AddWordFlowTests).
final class EditTranslationFlowTests: E2ETestCase {
    @MainActor
    func testManualTranslationEditIsSaved() throws {
        launch(.empty, prefill: "собака")

        let chip = element("scanWordChip-собака-0")
        waitForEnabled(chip)
        let edit = element("scanEditWordButton")
        // On a slow CI runner a long press can end before the context menu opens; press again.
        for _ in 0..<3 where !edit.exists {
            chip.press(forDuration: 1.5)
            if edit.waitForExistence(timeout: 5) { break }
        }
        waitForHittable(edit)
        edit.tap()

        let translation = element("translationField")
        waitForValue(translation, equals: "pies")
        replaceText(in: translation, with: "piesek")

        let save = element("saveWordButton")
        waitForEnabled(save)
        save.tap()
        dismissAchievementBannerIfPresent()

        let done = element("scanDoneButton")
        waitForHittable(done)
        done.tap()

        waitForDictionary()
        XCTAssertTrue(app.staticTexts["собака"].waitForExistence(timeout: 10), "Word missing in list")
        XCTAssertTrue(app.staticTexts["piesek"].waitForExistence(timeout: 10), "Edited translation missing in list")
    }

}
