import SwiftData
import XCTest
@testable import MojSlownik

/// The virtual sets of `CatalogStore`: summaries, items, entries and availability per workspace.
@MainActor
final class CatalogStoreSetTests: XCTestCase {
    private typealias F = CatalogFixtures

    private let food = CatalogSetKey(level: .a1, topic: .food)
    private let entries = [F.entry("water", topic: .food, rank: 1, term: "woda", gloss: "вода"),
                           F.entry("house", topic: .home, rank: 2, term: "dom", gloss: "дом"),
                           F.entry("bread", topic: .food, rank: 3, term: "chleb", gloss: "хлеб")]

    private func store() -> CatalogStore { CatalogStore(source: F.source(entries)) }

    private var polish: WorkspaceStore.Option {
        .init(id: WorkspaceID.legacy, termCode: "pl", translationCode: "ru", sortOrder: 0)
    }

    private var german: WorkspaceStore.Option {
        .init(id: UUID(), termCode: "de", translationCode: "ru", sortOrder: 1)
    }

    func testSummariesAreEmptyForAPairWithoutACatalog() {
        XCTAssertTrue(store().setSummaries(for: german, storedWords: []).isEmpty)
        XCTAssertTrue(store().setItems(for: german, set: food, storedWords: []).isEmpty)
        XCTAssertTrue(store().setEntries(for: german, set: food, storedWords: [], excluding: [], limit: 5).isEmpty)
        XCTAssertFalse(store().isAvailable(entries[0], for: german, storedWords: []))
    }

    func testEverySetIsListedEvenWhenEmptyAndWordsAreScopedToTheWorkspace() {
        let mine = catalogWord("woda", entryID: "water")
        let foreign = catalogWord("dom", entryID: "house")
        foreign.workspaceID = UUID()
        let summaries = store().setSummaries(for: polish, storedWords: [mine, foreign])
        XCTAssertEqual(summaries.map(\.set.rawValue), ["a1.food", "a1.home"])
        XCTAssertEqual(summaries.map(\.met), [1, 0], "a word of another workspace does not count")
        XCTAssertEqual(summaries.map(\.total), [2, 1])
    }

    func testSetEntriesAndSetWords() {
        let store = store()
        let word = catalogWord("woda", entryID: "water")
        XCTAssertEqual(store.setEntries(for: polish, set: food, storedWords: [word], excluding: [], limit: 5).map(\.id),
                       ["bread"])
        XCTAssertEqual(store.setWords(for: polish, set: food, storedWords: [word]), [word])
        XCTAssertTrue(store.setWords(for: polish, set: CatalogSetKey(level: .a1, topic: .home),
                                     storedWords: [word]).isEmpty)
    }

    func testNextEntriesWithoutASetEqualsEntriesAndWithASetEqualsSetEntries() {
        let store = store()
        XCTAssertEqual(store.nextEntries(for: polish, set: nil, storedWords: [], excluding: [], limit: 3),
                       store.entries(for: polish, storedWords: [], excluding: [], limit: 3))
        XCTAssertEqual(store.nextEntries(for: polish, set: food, storedWords: [], excluding: [], limit: 3).map(\.id),
                       ["water", "bread"])
        XCTAssertEqual(store.nextEntries(for: polish, set: food, storedWords: [], excluding: [], limit: 3),
                       store.setEntries(for: polish, set: food, storedWords: [], excluding: [], limit: 3))
    }

    func testAnEntryIsUnavailableAfterTheWordWasAddedAndForATermMatchedManualWord() throws {
        let store = store()
        let container = try F.container()
        XCTAssertTrue(store.isAvailable(entries[0], for: polish, storedWords: []))
        _ = try CatalogWordStore.add(entries[0], known: false, workspace: .legacy, container: container)
        let stored = try ModelContext(container).fetch(FetchDescriptor<Word>())
        XCTAssertFalse(store.isAvailable(entries[0], for: polish, storedWords: stored))
        XCTAssertTrue(store.isAvailable(entries[2], for: polish, storedWords: stored))
        XCTAssertFalse(store.isAvailable(entries[2], for: polish, storedWords: [catalogWord("Chleb")]),
                       "a manual word with the same term blocks the entry")
    }

    /// The batch form reads the words once and answers like `isAvailable` for every entry.
    func testAvailabilityMatchesIsAvailableForEveryEntry() {
        let store = store()
        let stored = [catalogWord("Chleb")]
        let available = store.availability(for: polish, storedWords: stored)
        for entry in entries {
            XCTAssertEqual(available(entry), store.isAvailable(entry, for: polish, storedWords: stored), entry.id)
        }
        XCTAssertFalse(available(entries[2]))
        XCTAssertFalse(store.availability(for: german, storedWords: [])(entries[0]), "no catalog for the pair")
    }
}
