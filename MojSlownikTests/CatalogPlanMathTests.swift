import SwiftData
import XCTest
@testable import MojSlownik

/// D-E: how catalog entries join the daily plan (slots, counts, "Keep going"), and the D-A schedule.
@MainActor
final class CatalogPlanMathTests: XCTestCase {
    private typealias F = CatalogFixtures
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

    /// Never-reviewed words that carry a catalog entry id (met through "Learn", not graded yet).
    private func catalogNewWords(_ count: Int, offset: Int = 0) throws -> [Word] {
        let words = (0..<count).map { index in
            let word = Word(russian: "каталог \(index + offset)", polish: "katalog \(index + offset)", side: .term,
                            createdAt: now.addingTimeInterval(Double(-index - offset - 1) * 60))
            word.catalogEntryID = "c\(index + offset)"
            return word
        }
        words.forEach { container.mainContext.insert($0) }
        try container.mainContext.save()
        return words
    }

    func testCatalogSlotsAreTheCatalogQuotaMinusMetCatalogWords() throws {
        let store = store()
        let quota = DailyPlan.NewWordQuota(own: 0, catalog: 5)
        XCTAssertEqual(store.catalogSlots(for: [], quota: quota, now: now), 5)
        XCTAssertEqual(store.catalogSlots(for: try catalogNewWords(3), quota: quota, now: now), 2)
        XCTAssertEqual(store.catalogSlots(for: try catalogNewWords(6, offset: 10), quota: quota, now: now), 0)
        XCTAssertEqual(store.catalogSlots(for: try newWords(4), quota: quota, now: now), 5,
                       "own never-reviewed words do not take catalog slots")
        XCTAssertEqual(store.catalogSlots(for: [], quota: .zero, now: now), 0, "the backlog rule plans 0")
        XCTAssertEqual(store.catalogSlots(for: [], quota: nil, now: now), 0)
    }

    func testAKnownWordIsNeitherNewNorInThePlanSoItsSlotReopens() throws {
        let known = Word(russian: "вода", polish: "woda", side: .term, createdAt: now)
        known.catalogEntryID = "water.noun"
        SRSEngine.knownState(now: now).write(to: known)
        container.mainContext.insert(known)
        XCTAssertEqual(store().catalogSlots(for: [known], quota: .init(own: 0, catalog: 5), now: now), 5)
        XCTAssertFalse(DailyPlan.isNew(known))
    }

    func testAWordIntroducedTodayReducesThePlannedCount() throws {
        let store = store()
        let words = try newWords(1)
        try store.review(.good, to: words[0], context: container.mainContext, now: now)
        let planned = store.plannedNewWordCount(goalMinutes: 5, words: words, now: now)
        XCTAssertEqual(planned, 4)
        let quota = store.newWordQuota(goalMinutes: 5, words: words, plannedNewWords: planned,
                                       availableCatalogEntries: 10, now: now)
        XCTAssertEqual(quota, .init(own: 0, catalog: 4), "own is short, so the catalog takes every planned slot")
        XCTAssertEqual(store.catalogSlots(for: words, quota: quota, now: now), 4)
    }

    // MARK: newWordQuota

    func testQuotaSplitsFiftyFiftyWithTheOddSlotForOwnWords() throws {
        let store = store()
        let own = try newWords(10)
        let quota = store.newWordQuota(goalMinutes: 5, words: own, plannedNewWords: 5, availableCatalogEntries: 10,
                                       now: now)
        XCTAssertEqual(quota, .init(own: 3, catalog: 2))
    }

    func testQuotaCountsNeverReviewedCatalogWordsOnTheCatalogSide() throws {
        let store = store()
        let words = try newWords(1) + catalogNewWords(4)
        // Own short (1) -> the catalog takes the rest, from met words first (no entries needed).
        let quota = store.newWordQuota(goalMinutes: 5, words: words, plannedNewWords: 5, availableCatalogEntries: 0,
                                       now: now)
        XCTAssertEqual(quota, .init(own: 1, catalog: 4))
        // A graded (known) word is neither side.
        let known = Word(russian: "вода", polish: "woda", side: .term, createdAt: now)
        SRSEngine.knownState(now: now).write(to: known)
        container.mainContext.insert(known)
        let withKnown = store.newWordQuota(goalMinutes: 5, words: [known], plannedNewWords: 5,
                                           availableCatalogEntries: 0, now: now)
        XCTAssertEqual(withKnown, .zero)
    }

    func testQuotaIsNilWithoutAPlanAndZeroUnderTheBacklogRule() throws {
        let store = store()
        XCTAssertNil(store.newWordQuota(goalMinutes: nil, words: [], plannedNewWords: 5, availableCatalogEntries: 5,
                                        now: now))
        XCTAssertNil(store.newWordQuota(goalMinutes: 5, words: [], plannedNewWords: nil, availableCatalogEntries: 5,
                                        now: now))
        XCTAssertEqual(store.newWordQuota(goalMinutes: 5, words: [], plannedNewWords: 0, availableCatalogEntries: 5,
                                          now: now), .zero)
    }

    func testReviewWordsWithAQuotaPicksTheOldestOnEachSide() throws {
        let store = store()
        let own = try newWords(4)
        let catalogWords = try catalogNewWords(4, offset: 10)
        let picked = store.reviewWords(for: own + catalogWords, plannedNewWords: 4,
                                       quota: .init(own: 2, catalog: 2), now: now)
        let oldestOwn = DailyPlan.oldestFirst(own).prefix(2)
        let oldestCatalog = DailyPlan.oldestFirst(catalogWords).prefix(2)
        XCTAssertEqual(Set(picked.map(\.persistentModelID)),
                       Set((oldestOwn + oldestCatalog).map(\.persistentModelID)))
        XCTAssertEqual(picked.count, 4)
    }

    func testReviewWordsWithoutAQuotaKeepsTheOldestFirstSelection() throws {
        let store = store()
        let words = try newWords(3) + catalogNewWords(3, offset: 10)
        let picked = store.reviewWords(for: words, plannedNewWords: 4, now: now)
        XCTAssertEqual(picked.map(\.persistentModelID), DailyPlan.oldestFirst(words).prefix(4).map(\.persistentModelID))
    }

    func testAPairWithoutCatalogWordsKeepsTheOldSelectionWhenAQuotaIsPassed() throws {
        let store = store()
        let own = try newWords(8)
        let quota = store.newWordQuota(goalMinutes: 5, words: own, plannedNewWords: 5, availableCatalogEntries: 0,
                                       now: now)
        XCTAssertEqual(quota, .init(own: 5, catalog: 0))
        XCTAssertEqual(store.reviewWords(for: own, plannedNewWords: 5, quota: quota, now: now)
                        .map(\.persistentModelID),
                       store.reviewWords(for: own, plannedNewWords: 5, now: now).map(\.persistentModelID))
    }

    func testProgressAndPlanSplitTotalsStayEqualWithAQuota() throws {
        let store = store()
        let words = try newWords(4) + catalogNewWords(3, offset: 10)
        let quota = DailyPlan.NewWordQuota(own: 2, catalog: 3)
        let progress = store.progress(for: words, plannedNewWords: 5, quota: quota, catalogNewWords: 1, now: now)
        let split = store.planSplit(for: words, plannedNewWords: 5, quota: quota, catalogNewWords: 1, now: now)
        XCTAssertEqual(progress.total, 6)
        XCTAssertEqual(split.total, progress.total)
        XCTAssertEqual(split.newWords, 6)
    }

    // MARK: todayPlan

    func testTodayPlanAsksTheClosureForPlannedPlusOneAndSplitsTheIntros() throws {
        let store = store()
        let own = try newWords(2)
        var limits: [Int] = []
        let entries = (0..<4).map { F.entry("e\($0)", topic: .food, rank: $0 + 1) }
        let plan = store.todayPlan(goalMinutes: 5, workspaceWords: own, includesCatalog: true,
                                   catalogEntries: { limit in limits.append(limit); return Array(entries.prefix(limit)) },
                                   now: now)
        XCTAssertEqual(limits, [6])
        XCTAssertEqual(plan.planned, 5)
        XCTAssertEqual(plan.quota, .init(own: 2, catalog: 3), "own is short by one: 3 catalog + 2 own")
        XCTAssertEqual(plan.intros.map(\.id), ["e0", "e1", "e2"])
        XCTAssertEqual(plan.catalogCount, 3)
        XCTAssertTrue(plan.catalogHasMoreBeyondPlan, "a fourth entry exists beyond the plan")
    }

    func testTodayPlanWithoutACatalogOrInFolderScopeHasNoQuotaAndNoIntros() throws {
        let store = store()
        var asked = false
        let plan = store.todayPlan(goalMinutes: 5, workspaceWords: try newWords(2), includesCatalog: false,
                                   catalogEntries: { _ in asked = true; return [] }, now: now)
        XCTAssertFalse(asked)
        XCTAssertNil(plan.quota)
        XCTAssertEqual(plan.intros, [])
        XCTAssertFalse(plan.catalogHasMoreBeyondPlan)
        XCTAssertEqual(plan.planned, 5)
    }

    func testTodayPlanWithoutAGoalOffersNoIntros() {
        let plan = store().todayPlan(goalMinutes: nil, workspaceWords: [], includesCatalog: true,
                                     catalogEntries: { Array([F.entry("a")].prefix($0)) }, now: now)
        XCTAssertNil(plan.planned)
        XCTAssertNil(plan.quota)
        XCTAssertEqual(plan.catalogCount, 0)
    }

    // MARK: Set session credit (AC-6)

    func testALearnedAndGradedSetWordCountsTowardTodayAndShrinksTheCatalogHalfFirst() throws {
        let store = store()
        let entry = F.entry("water.noun", topic: .food, term: "woda", gloss: "вода")
        let result = try CatalogWordStore.add(entry, known: false, workspace: .legacy, container: container, now: now)
        let word = try XCTUnwrap(container.mainContext.model(for: result.modelID) as? Word)
        XCTAssertEqual(store.plannedNewWordCount(goalMinutes: 5, words: [word], now: now), 5)
        try store.review(.good, to: word, context: container.mainContext, now: now)
        let planned = store.plannedNewWordCount(goalMinutes: 5, words: [word], now: now)
        XCTAssertEqual(planned, 4, "the word counts as introduced today")
        // Catalog target = floor(5 / 2) - 1 introduced = 1; the other 3 slots are own words.
        let withOwn = try XCTUnwrap(store.newWordQuota(goalMinutes: 5, words: [word] + newWords(10),
                                                       plannedNewWords: planned, availableCatalogEntries: 10, now: now))
        XCTAssertEqual(withOwn, .init(own: 3, catalog: 1))
        let second = F.entry("bread.noun", topic: .food, term: "chleb", gloss: "хлеб")
        let next = try CatalogWordStore.add(second, known: false, workspace: .legacy, container: container, now: now)
        let secondWord = try XCTUnwrap(container.mainContext.model(for: next.modelID) as? Word)
        try store.review(.good, to: secondWord, context: container.mainContext, now: now)
        let afterTwo = try XCTUnwrap(store.newWordQuota(
            goalMinutes: 5, words: [word, secondWord] + newWords(10),
            plannedNewWords: store.plannedNewWordCount(goalMinutes: 5, words: [word, secondWord], now: now),
            availableCatalogEntries: 10, now: now))
        XCTAssertEqual(afterTwo, .init(own: 3, catalog: 0), "the catalog half is used up")
    }

    // MARK: Keep going

    func testKeepGoingBatchSplitsTheGoalSizedBatchFiftyFifty() throws {
        let store = store()
        let own = try newWords(10)
        let batch = store.keepGoingBatch(for: own, plannedNewWords: 0, quota: .zero, goalMinutes: 5,
                                         availableExtraCatalogEntries: 10, now: now)
        XCTAssertEqual(batch.words.count, 3, "goal 5: 3 own words (odd slot) ...")
        XCTAssertEqual(batch.catalogEntries, 2, "... and 2 catalog entries")
    }

    func testKeepGoingBatchGivesTheShortSidesSlotsToTheOther() throws {
        let store = store()
        let short = store.keepGoingBatch(for: try newWords(1), plannedNewWords: 0, quota: .zero, goalMinutes: 5,
                                         availableExtraCatalogEntries: 10, now: now)
        XCTAssertEqual(short.words.count, 1)
        XCTAssertEqual(short.catalogEntries, 4)
        let noCatalog = store.keepGoingBatch(for: try newWords(10), plannedNewWords: 0, quota: .zero, goalMinutes: 5,
                                             availableExtraCatalogEntries: 0, now: now)
        XCTAssertEqual(noCatalog.words.count, 5)
        XCTAssertEqual(noCatalog.catalogEntries, 0)
    }

    func testKeepGoingBatchWithANilQuotaEqualsKeepGoingWords() throws {
        let store = store()
        let own = try newWords(8)
        let batch = store.keepGoingBatch(for: own, plannedNewWords: 0, quota: nil, goalMinutes: 5,
                                         availableExtraCatalogEntries: 10, now: now)
        XCTAssertEqual(batch.words.map(\.persistentModelID),
                       store.keepGoingWords(for: own, plannedNewWords: 0, goalMinutes: 5, now: now)
                        .map(\.persistentModelID))
        XCTAssertEqual(batch.catalogEntries, 0)
    }

    func testKeepGoingBatchCountsExtraCatalogWordsBeforeFurtherEntries() throws {
        let store = store()
        let words = try catalogNewWords(3)
        let batch = store.keepGoingBatch(for: words, plannedNewWords: 0, quota: .zero, goalMinutes: 5,
                                         availableExtraCatalogEntries: 10, now: now)
        XCTAssertEqual(batch.words.count, 3, "never-reviewed catalog words come first")
        XCTAssertEqual(batch.catalogEntries, 2, "own is short, so the catalog fills the batch of 5: 3 words + 2 entries")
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
