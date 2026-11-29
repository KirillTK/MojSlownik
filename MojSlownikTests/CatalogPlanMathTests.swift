import SwiftData
import XCTest
@testable import MojSlownik

/// D-E: how catalog entries join the daily plan (slots, counts, "Keep going"), and the D-A schedule.
@MainActor
final class CatalogPlanMathTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_794_225_600)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }
    private var container: ModelContainer!

    override func setUpWithError() throws {
        container = try CatalogFixtures.container()
    }

    private func store() -> DailyStudyStore {
        DailyStudyStore(repository: InMemoryDailyActivityRepository(), calendar: calendar, now: now)
    }

    private func newWords(_ count: Int) throws -> [Word] {
        let words = (0..<count).map { index in
            Word(russian: "слово \(index)", polish: "słowo \(index)", side: .term,
                 createdAt: now.addingTimeInterval(Double(-index - 1) * 60))
        }
        words.forEach { container.mainContext.insert($0) }
        try container.mainContext.save()
        return words
    }

    func testCatalogSlotsAreThePlannedCountMinusExistingNewWords() throws {
        let store = store()
        XCTAssertEqual(store.catalogSlots(for: [], plannedNewWords: 5, now: now), 5)
        XCTAssertEqual(store.catalogSlots(for: try newWords(3), plannedNewWords: 5, now: now), 2)
        XCTAssertEqual(store.catalogSlots(for: try newWords(6), plannedNewWords: 5, now: now), 0)
        XCTAssertEqual(store.catalogSlots(for: [], plannedNewWords: 0, now: now), 0, "the backlog rule plans 0")
        XCTAssertEqual(store.catalogSlots(for: [], plannedNewWords: nil, now: now), 0)
    }

    func testAKnownWordIsNeitherNewNorInThePlanSoItsSlotReopens() throws {
        let known = Word(russian: "вода", polish: "woda", side: .term, createdAt: now)
        SRSEngine.knownState(now: now).write(to: known)
        container.mainContext.insert(known)
        XCTAssertEqual(store().catalogSlots(for: [known], plannedNewWords: 5, now: now), 5)
        XCTAssertFalse(DailyPlan.isNew(known))
    }

    func testAWordIntroducedTodayReducesThePlannedCount() throws {
        let store = store()
        let words = try newWords(1)
        try store.review(.good, to: words[0], context: container.mainContext, now: now)
        let planned = store.plannedNewWordCount(goalMinutes: 5, words: words, now: now)
        XCTAssertEqual(planned, 4)
        XCTAssertEqual(store.catalogSlots(for: words, plannedNewWords: planned, now: now), 4)
    }

    func testProgressAndSplitCountCatalogEntriesAsNewWords() throws {
        let store = store()
        XCTAssertEqual(store.progress(for: [], plannedNewWords: 5, catalogNewWords: 5, now: now),
                       .init(completed: 0, remaining: 5))
        let split = store.planSplit(for: [], plannedNewWords: 5, catalogNewWords: 5, now: now)
        XCTAssertEqual(split, .init(reviews: 0, newWords: 5))
        let words = try newWords(2)
        let with = store.planSplit(for: words, plannedNewWords: 5, catalogNewWords: 3, now: now)
        XCTAssertEqual(with.total, store.progress(for: words, plannedNewWords: 5, catalogNewWords: 3, now: now).total)
        XCTAssertEqual(with.newWords, 5)
        XCTAssertEqual(with.reviews, 0)
    }

    func testExtraCatalogSlotsAreTheGoalBatchMinusExtraWords() throws {
        let store = store()
        XCTAssertEqual(store.extraCatalogSlots(for: [], plannedNewWords: 0, goalMinutes: 5, now: now), 5)
        XCTAssertEqual(store.extraCatalogSlots(for: try newWords(2), plannedNewWords: 0, goalMinutes: 5, now: now), 3)
    }

    func testOffersKeepGoing() throws {
        let store = store()
        // Day 1: five entries in the plan, seven available: no keep-going.
        XCTAssertFalse(store.offersKeepGoing(for: [], plannedNewWords: 5, catalogNewWords: 5,
                                             catalogHasMoreBeyondPlan: true, now: now))
        // The plan is done and only catalog entries are left.
        XCTAssertTrue(store.offersKeepGoing(for: [], plannedNewWords: 0, catalogNewWords: 0,
                                            catalogHasMoreBeyondPlan: true, now: now))
        // The catalog is exhausted and there are no extra words.
        XCTAssertFalse(store.offersKeepGoing(for: [], plannedNewWords: 0, catalogNewWords: 0,
                                             catalogHasMoreBeyondPlan: false, now: now))
        // Extra existing words still count.
        XCTAssertTrue(store.offersKeepGoing(for: try newWords(2), plannedNewWords: 0, catalogNewWords: 0,
                                            catalogHasMoreBeyondPlan: false, now: now))
        XCTAssertFalse(store.offersKeepGoing(for: [], plannedNewWords: nil, catalogNewWords: 0,
                                             catalogHasMoreBeyondPlan: true, now: now))
    }

    // MARK: SRSEngine.knownState

    func testKnownStateIsALearnedTwentyOneDayStateThatPassesEveryValidator() throws {
        let state = SRSEngine.knownState(now: now)
        XCTAssertEqual(state.intervalDays, 21)
        XCTAssertEqual(state.dueDate, now.addingTimeInterval(21 * 86_400))
        XCTAssertEqual(state.fsrsState, 2)
        XCTAssertTrue(try XCTUnwrap(state.memory).stability >= 21)
        XCTAssertTrue(FSRSMigration.isValid(try XCTUnwrap(state.memory)))
        let word = Word(russian: "вода", polish: "woda", side: .term, createdAt: now)
        state.write(to: word)
        XCTAssertEqual(StudyProgress.stage(of: word), .learned)
        XCTAssertFalse(DailyPlan.isNew(word))
        XCTAssertNil(ScheduleNormalizer.normalized(SRSState(word: word), uuid: word.uuid, now: now))
        // Below the 30-day achievement threshold.
        XCTAssertLessThan(word.intervalDays, 30)

        let record = RemoteWordRecord(
            id: UUID(), userID: UUID(), workspaceID: WorkspaceID.legacy, term: "woda", translation: "вода",
            enteredSide: "term", category: "food", createdAt: now, updatedAt: now, deletedAt: nil,
            easeFactor: word.easeFactor, intervalDays: word.intervalDays, repetitions: word.repetitions,
            dueDate: word.dueDate, lastReviewGrade: word.lastReviewGradeRawValue, knowledgeTier: 3,
            consecutiveSoftMisses: 0, lapseCount: 0, fsrsState: state.fsrsState, fsrsStability: state.fsrsStability,
            fsrsDifficulty: state.fsrsDifficulty, fsrsLearningStep: state.fsrsLearningStep,
            fsrsLastReview: state.fsrsLastReviewedAt)
        let owner = record.userID
        XCTAssertNoThrow(try RemoteRecordValidator.validate(
            record, ownerID: owner, known: KnownRemoteIDs(workspaceIDs: [WorkspaceID.legacy]), now: now))
    }

    func testAGoodReviewAfterKnownKeepsAtLeastTheKnownInterval() {
        let state = SRSEngine.knownState(now: now)
        let later = now.addingTimeInterval(21 * 86_400)
        XCTAssertGreaterThanOrEqual(SRSEngine.transition(.good, from: state, now: later).after.intervalDays, 21)
    }
}
