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

    func testSessionReviewLimitIsTheGoalOrTheDefault() {
        XCTAssertEqual(DailyPlan.sessionReviewLimit(goalMinutes: nil), 10)
        XCTAssertEqual(DailyPlan.sessionReviewLimit(goalMinutes: 5), 5)
        XCTAssertEqual(DailyPlan.sessionReviewLimit(goalMinutes: 20), 20)
        XCTAssertEqual(DailyPlan.sessionReviewLimit(goalMinutes: 7), 10, "an unknown value uses the default")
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
