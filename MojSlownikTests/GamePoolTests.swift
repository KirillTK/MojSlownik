import XCTest
import SwiftData
@testable import MojSlownik

@MainActor
final class GamePoolTests: XCTestCase {
    private typealias S = GameTestSupport

    func testMeaningSetsSplitOnCommaAndSemicolonAndNormalize() {
        XCTAssertEqual(GameMeaning.set("дом, жилище"), ["дом", "жилище"])
        XCTAssertEqual(GameMeaning.set("дом; жилище"), ["дом", "жилище"])
        XCTAssertEqual(GameMeaning.set("Дом "), ["дом"])
        XCTAssertEqual(GameMeaning.set(" , ;"), [])
        XCTAssertTrue(GameMeaning.share("Дом ", "дом"))
        XCTAssertTrue(GameMeaning.share("дом, жилище", "дом"))
        XCTAssertFalse(GameMeaning.share("дом", "кот"))
    }

    func testInactiveEmptyAndNilUUIDWordsAreSkipped() throws {
        let container = try ModelContainer(for: AppSchema.schema,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let good = Word(russian: "кот", polish: "kot", side: .term)
        let deleted = Word(russian: "дом", polish: "dom", side: .term)
        deleted.deletedAt = .now
        let noUUID = Word(russian: "вода", polish: "woda", side: .term)
        noUUID.uuid = nil
        let emptyTerm = Word(russian: "хлеб", polish: "  ", side: .term)
        let emptyTranslation = Word(russian: " ", polish: "chleb", side: .term)
        for word in [good, deleted, noUUID, emptyTerm, emptyTranslation] { container.mainContext.insert(word) }
        let pool = GamePool.workspace([good, deleted, noUUID, emptyTerm, emptyTranslation])
        XCTAssertEqual(pool.targets.map(\.term), ["kot"])
        XCTAssertTrue(pool.filler.isEmpty)
        XCTAssertEqual(pool.count, 1)
    }

    func testDedupeKeepsOldestForDuplicateTermAndTranslation() {
        let oldest = S.word("dom", "дом", age: 0)
        let sameTerm = S.word("Dom ", "жилище", age: 1)
        let sameTranslation = S.word("chata", "ДОМ", age: 2)
        let other = S.word("kot", "кот", age: 3)
        let pool = GamePool.make(targets: [other, sameTranslation, sameTerm, oldest])
        XCTAssertEqual(pool.targets.map(\.term), ["dom", "kot"], "oldest first, duplicates dropped")
        XCTAssertEqual(pool.targets.first?.id, oldest.id)
    }

    func testKnownPairsCoverDroppedDuplicates() {
        let pool = GamePool.make(targets: [S.word("dom", "дом, жилище", age: 0), S.word("dom", "дом", age: 1)])
        XCTAssertEqual(pool.count, 1)
        XCTAssertEqual(pool.knownPairs.count, 2)
        XCTAssertTrue(pool.isKnownPair(term: "dom", translation: "дом"))
        XCTAssertTrue(pool.isKnownPair(term: "dom", translation: "жилище"))
        XCTAssertFalse(pool.isKnownPair(term: "dom", translation: "кот"))
        XCTAssertFalse(pool.isKnownPair(term: "kot", translation: "дом"))
    }

    func testStoredPolysemousWordKnowsItsSingleMeaning() {
        let pool = GamePool.make(targets: [S.word("dom", "дом, жилище", age: 0)])
        XCTAssertTrue(pool.isKnownPair(term: "dom", translation: "дом"))
    }

    func testOrderIsOldestFirstWithIDTieBreak() {
        let older = S.word("a", "а", age: 1)
        let newer = S.word("b", "б", age: 2)
        XCTAssertEqual(GamePool.make(targets: [newer, older]).targets.map(\.term), ["a", "b"])
    }

    func testFillerDuplicatesOfTargetsAreDroppedAndWorkspacePoolHasNoFiller() {
        let target = S.word("dom", "дом", age: 5)
        let filler = [S.word("DOM", "x", age: 0), S.word("kot", "кот", age: 1), S.word("pies", "ДОМ", age: 2)]
        let pool = GamePool.make(targets: [target], filler: filler)
        XCTAssertEqual(pool.targets.map(\.term), ["dom"])
        XCTAssertEqual(pool.filler.map(\.term), ["kot"])
        XCTAssertEqual(pool.words.map(\.term), ["dom", "kot"])
        XCTAssertTrue(pool.isTarget(target.id))
        XCTAssertFalse(pool.isTarget(pool.filler[0].id))
        XCTAssertTrue(S.wordGamesPool.filler.isEmpty)
        XCTAssertEqual(S.wordGamesPool.targets.count, 8)
    }

    func testIsPlayableCountsTargetsAndFillerTogether() {
        for kind in GameKind.allCases {
            XCTAssertEqual(S.pool(5).isPlayable(for: kind).failureValue, .notEnoughWords(have: 5, need: 6))
            XCTAssertNil(S.pool(6).isPlayable(for: kind).failureValue)
        }
        let split = GamePool.make(targets: Array(S.numbered(6).prefix(3)),
                                  filler: (3..<6).map { S.word("f\($0)", "g\($0)", age: $0) })
        XCTAssertEqual(split.count, 6)
        XCTAssertNil(split.isPlayable(for: .timedPairs).failureValue)
    }

    func testPolysemousWordsKeepTrueFalseButBreakBoards() {
        var words = S.numbered(4)
        words.append(S.word("dom", "дом", age: 10))
        words.append(S.word("chata", "дом, жилище", age: 11))
        let pool = GamePool.make(targets: words)
        XCTAssertEqual(pool.count, 6)
        XCTAssertNil(pool.isPlayable(for: .trueFalse).failureValue)
        XCTAssertEqual(pool.isPlayable(for: .timedPairs).failureValue, .boardIncomplete)
        XCTAssertEqual(pool.isPlayable(for: .memory).failureValue, .boardIncomplete)
    }

    func testMemoryPlayabilityFollowsConfiguredPairs() {
        var words = S.numbered(4)
        words.append(S.word("dom", "дом", age: 10))
        words.append(S.word("chata", "дом, жилище", age: 11))
        let pool = GamePool.make(targets: words)
        var config = GameKind.memory.defaultConfig
        config.memoryPairs = 5
        XCTAssertNil(pool.isPlayable(for: .memory, config: config).failureValue)
    }

    func testEntryStatusSelector() {
        XCTAssertEqual(GamesEntryStatus.make(pool: S.pool(5), lastResult: nil), .minimum(have: 5))
        XCTAssertEqual(GamesEntryStatus.make(pool: S.pool(5), lastResult: (.memory, 9)), .minimum(have: 5))
        XCTAssertEqual(GamesEntryStatus.make(pool: S.pool(6), lastResult: nil), .intro)
        XCTAssertEqual(GamesEntryStatus.make(pool: S.pool(6), lastResult: (.trueFalse, 120)),
                       .lastResult(kind: .trueFalse, score: 120))
        // 6 words whose translations all mean the same: no kind has a distractor or a board.
        let same = GamePool.make(targets: (0..<6).map { S.word("t\($0)", "дом, x\($0)", age: $0) })
        XCTAssertEqual(same.count, 6)
        XCTAssertEqual(GamesEntryStatus.make(pool: same, lastResult: (.memory, 9)), .noDistinctWords)
    }
}
