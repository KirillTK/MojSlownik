import SwiftData
import XCTest
@testable import MojSlownik

final class DailyPlanTests: XCTestCase {
    func testOptionsAndDefaults() {
        XCTAssertEqual(DailyPlan.minuteOptions, [5, 10, 20, 30])
        XCTAssertEqual(DailyPlan.defaultMinutes, 10)
        XCTAssertEqual(DailyPlan.typicalMinutes, 10)
        XCTAssertEqual(DailyPlan.backlogFactor, 3)
        XCTAssertTrue(DailyPlan.minuteOptions.allSatisfy(DailyPlan.isAllowed))
        XCTAssertFalse(DailyPlan.isAllowed(15))
    }

    func testNewWordGoalMapsAllowedMinutesOneToOne() {
        for minutes in DailyPlan.minuteOptions { XCTAssertEqual(DailyPlan.newWordGoal(minutes: minutes), minutes) }
        for invalid in [nil, 0, 15, 31, -5] as [Int?] { XCTAssertNil(DailyPlan.newWordGoal(minutes: invalid)) }
    }

    func testPlannedNewWordsAndBacklogBoundary() {
        XCTAssertNil(DailyPlan.plannedNewWords(goal: nil, introducedToday: 0, reviewLoad: 99))
        let planned = [0, 3, 5, 7].map { DailyPlan.plannedNewWords(goal: 5, introducedToday: $0, reviewLoad: 0) }
        XCTAssertEqual(planned, [5, 2, 0, 0])
        XCTAssertEqual(DailyPlan.plannedNewWords(goal: 5, introducedToday: 0, reviewLoad: 15), 5, "3 x goal is not a backlog")
        XCTAssertEqual(DailyPlan.plannedNewWords(goal: 5, introducedToday: 0, reviewLoad: 16), 0)
    }

    func testIsNewFollowsTheLearningStage() {
        let word = Word(russian: "кот", polish: "kot", side: .term, createdAt: .now)
        XCTAssertTrue(DailyPlan.isNew(word))
        word.repetitions = 1
        XCTAssertFalse(DailyPlan.isNew(word))
    }

    func testTone() {
        XCTAssertEqual(DailyPlan.tone(minutes: 5), .relaxed)
        XCTAssertEqual(DailyPlan.tone(minutes: 10), .typical)
        XCTAssertEqual(DailyPlan.tone(minutes: 20), .serious)
        XCTAssertEqual(DailyPlan.tone(minutes: 30), .intensive)
    }

    func testOldestFirstSortsByCreatedAtThenUUID() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let late = Word(russian: "a", polish: "a", side: .term, createdAt: base.addingTimeInterval(60))
        let early = Word(russian: "b", polish: "b", side: .term, createdAt: base)
        let tieA = Word(russian: "c", polish: "c", side: .term, createdAt: base)
        let tieB = Word(russian: "d", polish: "d", side: .term, createdAt: base)
        tieA.uuid = UUID(uuidString: "00000000-0000-0000-0000-000000000001")
        tieB.uuid = UUID(uuidString: "00000000-0000-0000-0000-000000000002")
        early.uuid = UUID(uuidString: "00000000-0000-0000-0000-000000000009")
        let sorted = DailyPlan.oldestFirst([late, tieB, early, tieA])
        XCTAssertEqual(sorted.map(\.polish), ["c", "d", "b", "a"])
    }

    // MARK: Guided session review cap

    private func due(_ name: String, daysOverdue: Double, created: Double = 0) -> Word {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let word = Word(russian: name, polish: name, side: .term, createdAt: base.addingTimeInterval(created))
        word.repetitions = 2
        word.dueDate = base.addingTimeInterval(-daysOverdue * 86_400)
        return word
    }

    func testSessionSizeIsTen() {
        XCTAssertEqual(DailyPlan.sessionSize, 10)
    }

    func testBatchCountsTakeReviewsFirstUpToTheSize() {
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 14, own: 5, catalog: 5),
                       DailyPlan.BatchCounts(reviews: 10, own: 0, catalog: 0))
    }

    func testBatchCountsSplitFreeSlotsFiftyFiftyWithTheOddSlotToOwn() {
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 7, own: 5, catalog: 5),
                       DailyPlan.BatchCounts(reviews: 7, own: 2, catalog: 1))
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 0, own: 9, catalog: 9),
                       DailyPlan.BatchCounts(reviews: 0, own: 5, catalog: 5))
    }

    func testBatchCountsShortSideGivesItsSlots() {
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 0, own: 2, catalog: 9),
                       DailyPlan.BatchCounts(reviews: 0, own: 2, catalog: 8))
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 0, own: 9, catalog: 0),
                       DailyPlan.BatchCounts(reviews: 0, own: 9, catalog: 0))
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 3, own: 0, catalog: 0),
                       DailyPlan.BatchCounts(reviews: 3, own: 0, catalog: 0))
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 0, own: 4, catalog: 3).total, 7, "a short batch is not topped up")
    }

    func testBatchCountsClampNegatives() {
        XCTAssertEqual(DailyPlan.batchCounts(reviews: -3, own: -1, catalog: -2),
                       DailyPlan.BatchCounts(reviews: 0, own: 0, catalog: 0))
        XCTAssertEqual(DailyPlan.batchCounts(reviews: 2, own: -4, catalog: 3),
                       DailyPlan.BatchCounts(reviews: 2, own: 0, catalog: 3))
        XCTAssertEqual(DailyPlan.batchCounts(size: -5, reviews: 2, own: 2, catalog: 2).total, 0)
    }

    func testHeroAction() {
        XCTAssertEqual(DailyPlan.heroAction(planDone: false, completedToday: 0, batch: .plan), .start)
        XCTAssertEqual(DailyPlan.heroAction(planDone: false, completedToday: 3, batch: .plan), .continue)
        XCTAssertEqual(DailyPlan.heroAction(planDone: true, completedToday: 5, batch: .plan), .learnMore)
        XCTAssertEqual(DailyPlan.heroAction(planDone: true, completedToday: 5, batch: .extra), .learnMore)
        XCTAssertEqual(DailyPlan.heroAction(planDone: true, completedToday: 5, batch: .none), .freePractice)
        XCTAssertEqual(DailyPlan.heroAction(planDone: false, completedToday: 0, batch: .none), .freePractice)
        XCTAssertEqual(DailyPlan.heroAction(planDone: false, completedToday: 0, batch: .extra), .learnMore,
                       "a folder whose plan words are all elsewhere")
        XCTAssertEqual(DailyPlan.heroAction(planDone: false, completedToday: 4, batch: .extra), .learnMore)
    }

    func testDayCardGainedWithinThePlan() {
        let card = DailyPlan.dayCard(beforeCompleted: 14, beforeTotal: 60, afterCompleted: 24, afterTotal: 60)
        XCTAssertEqual(card.start, 14.0 / 60)
        XCTAssertEqual(card.end, 24.0 / 60)
        XCTAssertEqual(card.result, .gained(10))
    }

    func testDayCardGoalReachedWhenThePlanCompletes() {
        let card = DailyPlan.dayCard(beforeCompleted: 50, beforeTotal: 60, afterCompleted: 60, afterTotal: 60)
        XCTAssertEqual(card.end, 1)
        XCTAssertEqual(card.result, .goalReached)
    }

    func testDayCardAfterThePlanStaysFullAndShowsTheGain() {
        let card = DailyPlan.dayCard(beforeCompleted: 20, beforeTotal: 20, afterCompleted: 30, afterTotal: 30)
        XCTAssertEqual(card.start, 1)
        XCTAssertEqual(card.end, 1)
        XCTAssertEqual(card.result, .gained(10), "not goalReached: the plan was already done")
    }

    func testDayCardStartNeverExceedsEnd() {
        let card = DailyPlan.dayCard(beforeCompleted: 10, beforeTotal: 10, afterCompleted: 10, afterTotal: 12)
        XCTAssertEqual(card.start, card.end)
        XCTAssertEqual(card.result, .none)
    }

    func testDayCardNoGainAndEmptyTotals() {
        XCTAssertEqual(DailyPlan.dayCard(beforeCompleted: 3, beforeTotal: 5, afterCompleted: 3, afterTotal: 5).result,
                       .none)
        let empty = DailyPlan.dayCard(beforeCompleted: 0, beforeTotal: 0, afterCompleted: 0, afterTotal: 0)
        XCTAssertEqual(empty, DailyPlan.DayCard(start: 0, end: 0, result: .none))
    }

    func testReviewBatchTakesPendingFirstThenTheMostOverdue() {
        let a = due("a", daysOverdue: 1)
        let b = due("b", daysOverdue: 9)
        let c = due("c", daysOverdue: 5)
        let d = due("d", daysOverdue: 2)
        let batch = DailyPlan.reviewBatch([a, b, c, d], pendingIDs: [d.persistentModelID], limit: 3)
        XCTAssertEqual(batch.map(\.polish), ["d", "b", "c"])
    }

    func testReviewBatchBreaksTiesByCreatedAtAndHandlesTheLimits() {
        let newer = due("newer", daysOverdue: 3, created: 60)
        let older = due("older", daysOverdue: 3, created: 0)
        XCTAssertEqual(DailyPlan.reviewBatch([newer, older], pendingIDs: [], limit: 1).map(\.polish), ["older"])
        XCTAssertTrue(DailyPlan.reviewBatch([newer, older], pendingIDs: [], limit: 0).isEmpty)
        XCTAssertTrue(DailyPlan.reviewBatch([newer, older], pendingIDs: [], limit: -2).isEmpty)
        XCTAssertEqual(DailyPlan.reviewBatch([newer, older], pendingIDs: [], limit: 9).map(\.polish),
                       ["older", "newer"])
    }
}
