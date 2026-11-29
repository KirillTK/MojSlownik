import SwiftData
import XCTest
@testable import MojSlownik

@MainActor
final class FlashcardQueueTests: XCTestCase {
    private typealias F = CatalogFixtures
    private var container: ModelContainer!
    private var wordIDs: [PersistentIdentifier] = []

    override func setUpWithError() throws {
        container = try F.container()
        let context = container.mainContext
        for term in ["a", "b", "c"] {
            let word = catalogWord(term)
            context.insert(word)
        }
        try context.save()
        wordIDs = try context.fetch(FetchDescriptor<Word>(sortBy: [SortDescriptor(\.polish)])).map(\.persistentModelID)
    }

    private let one = F.entry("one"), two = F.entry("two"), three = F.entry("three")

    func testIntrosComeFirstAndTotalCountsReservedRecallSlots() {
        let queue = FlashcardQueue(words: [wordIDs[0]], intros: [one, two], order: .introsFirst)
        XCTAssertEqual(queue.items, [.intro(one), .intro(two), .word(wordIDs[0])])
        XCTAssertEqual(queue.total, 3 + 2)
        XCTAssertEqual(queue.currentItem, .intro(one))
        XCTAssertEqual(queue.introEntryIDs, ["one", "two"])
        XCTAssertEqual(FlashcardQueue(words: wordIDs).total, 3, "a plain session counts its words")
    }

    func testLearnAppendsTheRecallCardAtTheEndAndKeepsTheTotal() {
        var queue = FlashcardQueue(words: [wordIDs[0]], intros: [one])
        let before = queue.total
        queue.learn(modelID: wordIDs[1])
        XCTAssertEqual(queue.items.last, .word(wordIDs[1]))
        XCTAssertEqual(queue.total, before)
        XCTAssertEqual(queue.currentItem, .word(wordIDs[0]))
    }

    func testKnownQueuesTheReplacementAndGrowsTheTotalByOne() {
        var queue = FlashcardQueue(words: [], intros: [one])
        let before = queue.total
        queue.markKnown(replacement: two)
        XCTAssertEqual(queue.items.last, .intro(two))
        XCTAssertEqual(queue.total, before + 1)
        XCTAssertEqual(queue.currentItem, .intro(two))
        XCTAssertEqual(queue.introEntryIDs, ["one", "two"])
        var none = FlashcardQueue(words: [], intros: [one])
        none.markKnown(replacement: nil)
        XCTAssertNil(none.currentItem)
        XCTAssertEqual(none.total, 1)
    }

    func testUndoShowsTheCardAgainAndDropsAnUnreachedReplacement() {
        var queue = FlashcardQueue(words: [wordIDs[0]], intros: [one])
        queue.markKnown(replacement: two)
        queue.undoKnown(one)
        XCTAssertEqual(queue.currentItem, .intro(one))
        XCTAssertFalse(queue.items.contains(.intro(two)), "the unreached replacement is removed")
        XCTAssertEqual(queue.introEntryIDs, ["one"])
        XCTAssertEqual(queue.unresolvedIntroIDs, ["one"])
        XCTAssertEqual(queue.total, 2 + 1)
    }

    func testUndoKeepsAReachedReplacement() {
        var queue = FlashcardQueue(words: [], intros: [one])
        queue.markKnown(replacement: two)
        queue.learn(modelID: wordIDs[0])     // the replacement was reached and answered
        queue.undoKnown(one)
        XCTAssertTrue(queue.items.contains(.intro(two)))
        XCTAssertEqual(queue.currentItem, .intro(one))
        XCTAssertEqual(queue.introEntryIDs, ["one", "two"])
    }

    func testUndoAfterTheLastIntroBringsTheSessionBack() {
        var queue = FlashcardQueue(words: [], intros: [one])
        queue.markKnown(replacement: nil)
        XCTAssertNil(queue.currentItem, "the session is over: the completed screen shows")
        queue.undoKnown(one)
        XCTAssertEqual(queue.currentItem, .intro(one), "Undo over the completed screen returns to the card")
        XCTAssertEqual(queue.total, 1 + 1)
    }

    func testAgainReappendsAndDistinctWordsAreCounted() {
        var queue = FlashcardQueue(words: [wordIDs[0], wordIDs[1]])
        queue.appendAgain(.word(wordIDs[0]))
        XCTAssertEqual(queue.items.count, 3)
        XCTAssertEqual(queue.distinctWordCount, 2)
        queue.advance()
        XCTAssertEqual(queue.currentItem, .word(wordIDs[1]))
    }

    func testResolveSkipsDeletedWordsButShowsAJustLearnedWord() throws {
        let context = container.mainContext
        let resolve: (PersistentIdentifier) -> Word? = {
            guard let word = context.model(for: $0) as? Word, word.isActive else { return nil }
            return word
        }
        var queue = FlashcardQueue(words: [wordIDs[0], wordIDs[1]])
        try XCTUnwrap(context.model(for: wordIDs[0]) as? Word).markDeleted(now: .now)
        let current = try XCTUnwrap(queue.resolveCurrent(using: resolve))
        XCTAssertEqual(current.index, 1)
        queue.skipUnresolved(using: resolve)
        XCTAssertEqual(queue.index, 1)

        // The only item left is a word CatalogWordStore just saved through another context.
        var learned = FlashcardQueue(words: [], intros: [F.entry("water.noun", term: "woda", gloss: "вода")])
        let result = try CatalogWordStore.add(F.entry("water.noun", term: "woda", gloss: "вода"), known: false,
                                              workspace: .legacy, container: container)
        learned.learn(modelID: result.modelID)
        guard case .word(let word)? = learned.resolveCurrent(using: resolve)?.card else {
            return XCTFail("the learned word must be shown, not skipped")
        }
        XCTAssertEqual(word.catalogEntryID, "water.noun")
        learned.advance()
        XCTAssertNil(learned.resolveCurrent(using: resolve), "then the session is over")
    }

    // MARK: Order

    func testInterleavedStartsWithAnIntroAndAppendsTheRestOfTheLongerList() {
        let more = FlashcardQueue(words: [wordIDs[0], wordIDs[1]], intros: [one, two, three])
        XCTAssertEqual(more.items, [.intro(one), .word(wordIDs[0]), .intro(two), .word(wordIDs[1]), .intro(three)])
        let fewer = FlashcardQueue(words: wordIDs, intros: [one])
        XCTAssertEqual(fewer.items, [.intro(one), .word(wordIDs[0]), .word(wordIDs[1]), .word(wordIDs[2])])
        XCTAssertEqual(more.total, 5 + 3, "every item plus one recall slot per intro")
    }

    func testIntrosFirstKeepsEveryIntroBeforeTheWords() {
        let queue = FlashcardQueue(words: [wordIDs[0], wordIDs[1]], intros: [one, two], order: .introsFirst)
        XCTAssertEqual(queue.items, [.intro(one), .intro(two), .word(wordIDs[0]), .word(wordIDs[1])])
    }

    func testLearnKnownAndUndoWorkOnPositionsWithInterleaving() {
        var queue = FlashcardQueue(words: [wordIDs[0], wordIDs[1]], intros: [one, two])
        queue.learn(modelID: wordIDs[2])
        XCTAssertEqual(queue.items.last, .word(wordIDs[2]), "the recall card goes to the end")
        XCTAssertEqual(queue.index, 1)
        queue.advance()
        XCTAssertEqual(queue.currentItem, .intro(two))
        queue.markKnown(replacement: three)
        XCTAssertEqual(queue.items.last, .intro(three))
        XCTAssertEqual(queue.currentItem, .word(wordIDs[1]))
        queue.undoKnown(two)
        XCTAssertEqual(queue.currentItem, .intro(two), "undo reinserts the card at the current position")
        XCTAssertFalse(queue.items.contains(.intro(three)), "the unreached replacement is dropped")
    }

    // MARK: Availability

    func testResolveSkipsAnIntroThatIsNoLongerAvailable() throws {
        let resolve: (PersistentIdentifier) -> Word? = { self.container.mainContext.model(for: $0) as? Word }
        let queue = FlashcardQueue(words: [wordIDs[0]], intros: [one, two], order: .introsFirst)
        let resolved = try XCTUnwrap(queue.resolveCurrent(using: resolve, isIntroAvailable: { $0.id != "one" }))
        XCTAssertEqual(resolved.index, 1)
        guard case .intro(let entry) = resolved.card else { return XCTFail("the next intro is shown") }
        XCTAssertEqual(entry, two)
    }

    func testSkipUnresolvedUnreservesAnUnavailableIntro() {
        let resolve: (PersistentIdentifier) -> Word? = { self.container.mainContext.model(for: $0) as? Word }
        var queue = FlashcardQueue(words: [wordIDs[0]], intros: [one, two], order: .introsFirst)
        XCTAssertEqual(queue.total, 3 + 2)
        queue.skipUnresolved(using: resolve, isIntroAvailable: { $0.id != "one" })
        XCTAssertEqual(queue.index, 1)
        XCTAssertEqual(queue.unresolvedIntroIDs, ["two"])
        XCTAssertEqual(queue.total, 3 + 1, "the skipped intro no longer reserves a recall slot")
    }

    func testAPendingKnownEntryIsNotSkippedAndUndoRestoresIt() {
        let resolve: (PersistentIdentifier) -> Word? = { self.container.mainContext.model(for: $0) as? Word }
        var queue = FlashcardQueue(words: [], intros: [one], order: .introsFirst)
        queue.markKnown(replacement: nil)
        queue.undoKnown(one)
        // The known entry was never written, so it is still available and its card is shown again.
        XCTAssertEqual(queue.resolveCurrent(using: resolve, isIntroAvailable: { _ in true })?.card.isIntro(one), true)
    }
}

private extension FlashcardQueue.Resolved {
    func isIntro(_ entry: CatalogEntry) -> Bool {
        if case .intro(let shown) = self { return shown == entry }
        return false
    }
}
