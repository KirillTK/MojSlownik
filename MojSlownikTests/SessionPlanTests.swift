import SwiftData
import XCTest
@testable import MojSlownik

/// `DailyStudyStore.sessionPlan` and `setAction`: the session is built from the same plan as Today.
@MainActor
final class SessionPlanTests: XCTestCase {
    private typealias F = CatalogFixtures

    private let now = Date(timeIntervalSince1970: 1_794_225_600)
    private let food = CatalogSetKey(level: .a1, topic: .food)
    private var container: ModelContainer!

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }

    override func setUpWithError() throws {
        container = try F.container()
    }

    private func store() -> DailyStudyStore {
        DailyStudyStore(repository: InMemoryDailyActivityRepository(), calendar: calendar, now: now)
    }

    private func word(_ term: String, entryID: String? = nil, interval: Double = 0, age: Double = 0,
                      due: Date? = nil) -> Word {
        let word = Word(russian: "x\(term)", polish: term, side: .term, createdAt: now.addingTimeInterval(-age))
        word.catalogEntryID = entryID
        if interval > 0 {
            word.repetitions = 3
            word.intervalDays = interval
            word.dueDate = due ?? now.addingTimeInterval(interval * 86_400)
        }
        container.mainContext.insert(word)
        return word
    }

    private func entries(_ count: Int) -> [CatalogEntry] {
        (0..<count).map { F.entry("e\($0)", topic: .food, rank: $0 + 1, term: "term\($0)") }
    }

    /// Records every `(set, limit)` call of the entries closure.
    private final class Calls { var values: [(CatalogSetKey?, Int)] = [] }

    private func plan(_ session: FlashcardSession, store: DailyStudyStore, words: [Word], scope: [Word]? = nil,
                      includesCatalog: Bool = true, goal: Int? = 5, available: Int = 10,
                      setWords: [Word] = [], calls: Calls = Calls()) -> DailyStudyStore.SessionPlan {
        let supply = entries(available)
        return store.sessionPlan(session, workspaceWords: words, scopeWords: scope ?? words,
                                 includesCatalog: includesCatalog, goalMinutes: goal,
                                 catalogEntries: { set, limit in
                                     calls.values.append((set, limit))
                                     return Array(supply.prefix(limit))
                                 },
                                 setWords: { _ in setWords }, now: now)
    }

    func testReviewUsesTheTodayPlanQuotaAndInterleaves() {
        let own = [word("a", age: 300), word("b", age: 200)]
        let calls = Calls()
        let result = plan(.review, store: store(), words: own, calls: calls)
        XCTAssertEqual(result.intros.map(\.id), ["e0", "e1", "e2"], "3 catalog + 2 own")
        XCTAssertEqual(Set(result.words.map(\.polish)), ["a", "b"])
        XCTAssertEqual(result.order, .interleaved)
        XCTAssertFalse(result.isFreePractice)
        XCTAssertTrue(calls.values.allSatisfy { $0.0 == nil }, "the whole catalog, not a set")
    }

    func testKeepGoingAddsTheBatchToThePlansIntros() {
        let calls = Calls()
        let own = (0..<10).map { word("o\($0)", age: Double(1000 - $0)) }
        let taken = word("done", interval: 30)
        let result = plan(.keepGoing, store: store(), words: own + [taken], calls: calls)
        // Today's plan is 2 catalog intros + 3 own words; the batch of 5 adds 2 entries and 3 own words.
        XCTAssertEqual(result.intros.count, 4)
        XCTAssertEqual(result.words.count, 6)
        XCTAssertTrue(calls.values.allSatisfy { $0.0 == nil })
        XCTAssertEqual(calls.values.last?.1, 2 + 5, "asks for the plan's intros plus the batch size")
        XCTAssertEqual(result.order, .interleaved)
    }

    func testSetSessionServesTheSetsEntriesFirstThenItsDueWords() {
        let due = word("woda", entryID: "water", interval: 30, due: now.addingTimeInterval(-86_400))
        let notDue = word("chleb", entryID: "bread", interval: 30)
        let calls = Calls()
        let store = store()
        let result = plan(.set(food), store: store, words: [due, notDue], goal: 5, setWords: [due, notDue],
                          calls: calls)
        XCTAssertEqual(calls.values.count, 1)
        XCTAssertEqual(calls.values.first?.0, food)
        XCTAssertEqual(calls.values.first?.1, 5, "goal 5 gives a batch of 5")
        XCTAssertEqual(result.words, [due], "a non-due learned set word is not in the session")
        XCTAssertEqual(result.order, .introsFirst)
        XCTAssertFalse(result.isFreePractice)

        let defaults = Calls()
        _ = plan(.set(food), store: store, words: [], goal: nil, calls: defaults)
        XCTAssertEqual(defaults.values.first?.1, DailyPlan.defaultMinutes)
    }

    func testSetSessionIncludesNeverGradedWordsOfTheSetOnly() {
        let pending = word("woda", entryID: "water")
        let outside = word("outside")
        let result = plan(.set(food), store: store(), words: [pending, outside], setWords: [pending])
        XCTAssertEqual(result.words, [pending])
    }

    func testHardWordsSessionHasOnlyHardWords() {
        let hard = word("hard")
        hard.repetitions = 1
        hard.intervalDays = 1
        hard.lapseCount = 7
        hard.easeFactor = 1.3
        hard.lastReviewGradeRawValue = ReviewGrade.again.rawValue
        let easy = word("easy", interval: 30)
        let result = plan(.hardWords, store: store(), words: [hard, easy])
        XCTAssertEqual(result.words, [hard])
        XCTAssertTrue(result.intros.isEmpty)
    }

    func testNothingDueAndNoIntrosIsFreePractice() {
        let learned = [word("a", interval: 30), word("b", interval: 30)]
        let result = plan(.review, store: store(), words: learned, available: 0)
        XCTAssertTrue(result.isFreePractice)
        XCTAssertEqual(result.words, learned)
        XCTAssertTrue(result.intros.isEmpty)
    }

    func testFolderScopeHasNoIntrosAndKeepsTheOldSelection() {
        let own = (0..<8).map { word("o\($0)", age: Double(1000 - $0)) }
        let calls = Calls()
        let review = plan(.review, store: store(), words: own, includesCatalog: false, calls: calls)
        XCTAssertTrue(review.intros.isEmpty)
        XCTAssertEqual(review.words.count, 5, "the plain oldest-first selection of the goal")
        let more = plan(.keepGoing, store: store(), words: own, includesCatalog: false, calls: calls)
        XCTAssertTrue(more.intros.isEmpty)
        XCTAssertEqual(more.words.count, 8)
        XCTAssertTrue(calls.values.isEmpty, "the catalog is not asked in a folder")
    }

    // MARK: Guided Today session (.today caps reviews at the goal)

    /// Eight due reviews, `r0` the most overdue; goal 5 is not a backlog (8 <= 15).
    private func dueReviews() -> [Word] {
        (0..<8).map { word("r\($0)", interval: 30, age: Double(500 - $0),
                           due: now.addingTimeInterval(-Double(8 - $0) * 86_400)) }
    }

    private func newOwn(_ count: Int) -> [Word] {
        (0..<count).map { word("n\($0)", age: Double(1000 - $0)) }
    }

    private func reviewNames(_ words: [Word]) -> [String] {
        words.map(\.polish).filter { $0.hasPrefix("r") }
    }

    func testTodayCapsReviewsAtTheGoalAndKeepsPlannedNewWordsAndIntros() {
        let reviews = dueReviews()
        let result = plan(.today, store: store(), words: reviews + newOwn(6))
        XCTAssertEqual(reviewNames(result.words), ["r0", "r1", "r2", "r3", "r4"], "the most overdue five")
        XCTAssertEqual(result.words.count - 5, 3, "3 own new words of the 50/50 plan")
        XCTAssertEqual(result.intros.count, 2)
        XCTAssertFalse(result.isFreePractice)
    }

    func testTodayKeepsPendingReviewsInsideTheCap() {
        let reviews = dueReviews()
        let store = store()
        try? store.record(wordID: reviews[7].persistentModelID, grade: .again, now: now)
        let result = plan(.today, store: store, words: reviews)
        XCTAssertEqual(result.words.count, 5)
        XCTAssertTrue(result.words.contains { $0.polish == "r7" }, "pending first, although least overdue")
    }

    func testTodayInFolderScopeIsCappedAndHasNoIntros() {
        let words = dueReviews() + newOwn(8)
        let calls = Calls()
        let result = plan(.today, store: store(), words: words, includesCatalog: false, calls: calls)
        XCTAssertEqual(reviewNames(result.words).count, 5)
        XCTAssertEqual(result.words.count, 10, "5 reviews + the plan's 5 new words")
        XCTAssertTrue(result.intros.isEmpty)
        XCTAssertTrue(calls.values.isEmpty)
    }

    func testReviewAndOtherSessionsStayUncapped() {
        let words = dueReviews() + newOwn(6)
        XCTAssertEqual(reviewNames(plan(.review, store: store(), words: words).words).count, 8)
        XCTAssertEqual(reviewNames(plan(.keepGoing, store: store(), words: words).words).count, 8)
        XCTAssertEqual(plan(.set(food), store: store(), words: words, setWords: dueReviews()).words.count, 8)
        let hard = word("hard")
        hard.repetitions = 1
        hard.lapseCount = 7
        hard.easeFactor = 1.3
        XCTAssertEqual(plan(.hardWords, store: store(), words: [hard] + dueReviews()).words, [hard])
    }

    func testTodayWithoutAGoalStillCapsReviewsAtTheDefault() {
        let reviews = (0..<15).map { word("r\($0)", interval: 30, age: Double(500 - $0),
                                          due: now.addingTimeInterval(-Double(15 - $0) * 86_400)) }
        let today = plan(.today, store: store(), words: reviews, goal: nil)
        XCTAssertEqual(today.words.count, 10)
        XCTAssertEqual(today.words.first?.polish, "r0", "the most overdue first")
        XCTAssertEqual(plan(.review, store: store(), words: reviews, goal: nil).words.count, 15, ".review stays uncapped")
    }

    func testTodayFreePracticeMatchesReview() {
        let learned = [word("a", interval: 30), word("b", interval: 30)]
        let today = plan(.today, store: store(), words: learned, available: 0)
        let review = plan(.review, store: store(), words: learned, available: 0)
        XCTAssertTrue(today.isFreePractice)
        XCTAssertEqual(today.words, review.words)
        XCTAssertEqual(today.intros.count, review.intros.count)
    }

    func testProgressStillCountsEveryDueReview() {
        let words = dueReviews() + newOwn(6)
        XCTAssertEqual(store().progress(for: words, plannedNewWords: 5, now: now).remaining, 8 + 5)
    }

    // MARK: setAction

    func testSetActionIsLearnWhenEntriesAreAvailable() {
        XCTAssertEqual(store().setAction(setWords: [], availableEntries: 2, now: now), .learn)
    }

    func testSetActionCountsDueAndNeverGradedWords() {
        let due = word("a", entryID: "a", interval: 30, due: now.addingTimeInterval(-86_400))
        let pending = word("b", entryID: "b")
        let later = word("c", entryID: "c", interval: 30)
        XCTAssertEqual(store().setAction(setWords: [due, pending, later], availableEntries: 0, now: now), .review(2))
    }

    func testSetActionIsDoneWhenNothingIsLeft() {
        XCTAssertEqual(store().setAction(setWords: [word("c", entryID: "c", interval: 30)], availableEntries: 0,
                                         now: now), .done)
    }
}

final class FlashcardSessionTests: XCTestCase {
    func testReplacementSetIsTheKeyOnlyForASetSession() {
        let key = CatalogSetKey(level: .a1, topic: .home)
        XCTAssertEqual(FlashcardSession.set(key).replacementSet, key)
        XCTAssertNil(FlashcardSession.review.replacementSet)
        XCTAssertNil(FlashcardSession.today.replacementSet)
        XCTAssertNil(FlashcardSession.keepGoing.replacementSet)
        XCTAssertNil(FlashcardSession.hardWords.replacementSet)
    }
}
