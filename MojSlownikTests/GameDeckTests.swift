import XCTest
@testable import MojSlownik

final class GameDeckTests: XCTestCase {
    private typealias S = GameTestSupport

    private func draw(_ count: Int, from pool: GamePool, order: GameOrder) -> [String] {
        var deck = GameDeck(pool: pool, order: order)
        return (0..<count).compactMap { _ in deck.next()?.term }
    }

    func testStableOrderFollowsThePool() {
        let pool = S.wordGamesPool
        XCTAssertEqual(draw(8, from: pool, order: .stable), pool.words.map(\.term))
    }

    func testSameSeedSameOrderDifferentSeedDiffers() {
        let pool = S.pool(12)
        let a = draw(12, from: pool, order: .shuffled(seed: 1))
        XCTAssertEqual(a, draw(12, from: pool, order: .shuffled(seed: 1)))
        XCTAssertNotEqual(a, draw(12, from: pool, order: .shuffled(seed: 2)))
        XCTAssertEqual(Set(a), Set(pool.words.map(\.term)))
    }

    func testACycleReusesWordsAfterExhaustion() {
        let pool = S.pool(6)
        let drawn = draw(13, from: pool, order: .stable)
        XCTAssertEqual(drawn.count, 13)
        XCTAssertEqual(Array(drawn.prefix(6)), Array(drawn[6..<12]))
    }

    func testTargetsAreDrawnBeforeFiller() {
        let targets = S.numbered(3)
        let filler = (3..<7).map { S.word("f\($0)", "g\($0)", age: $0) }
        let pool = GamePool.make(targets: targets, filler: filler)
        for order in [GameOrder.stable, .shuffled(seed: 9)] {
            let drawn = draw(3, from: pool, order: order)
            XCTAssertTrue(drawn.allSatisfy { $0.hasPrefix("t") }, "\(drawn)")
        }
        XCTAssertTrue(draw(4, from: pool, order: .stable).last!.hasPrefix("f"))
    }

    func testNextNeverConflictsWithTheBoardByMeaning() {
        let board = [S.word("a", "дом, жилище", age: 0)]
        let pool = GamePool.make(targets: [S.word("b", "жилище", age: 1), S.word("a", "x", age: 2),
                                           S.word("c", "кот", age: 3)])
        var deck = GameDeck(pool: pool, order: .stable)
        for _ in 0..<6 {
            let next = deck.next(conflictingWith: board)
            XCTAssertEqual(next?.term, "c", "b shares a translation meaning, a shares the term")
        }
    }

    func testNoImmediateRepeatUnlessOnlyCandidate() {
        var deck = GameDeck(pool: S.pool(3), order: .stable)
        var previous: String?
        for _ in 0..<12 {
            let word = deck.next()?.term
            XCTAssertNotEqual(word, previous)
            previous = word
        }
        var single = GameDeck(pool: S.pool(1), order: .stable)
        XCTAssertEqual(single.next()?.term, "t0")
        XCTAssertEqual(single.next()?.term, "t0", "the only candidate may repeat")
    }

    func testNilOnlyWhenNoCandidateFits() {
        let pool = GamePool.make(targets: [S.word("a", "x", age: 0)])
        var deck = GameDeck(pool: pool, order: .stable)
        XCTAssertNil(deck.next(conflictingWith: [S.word("b", "x", age: 1)]))
        XCTAssertNotNil(deck.next())
        var empty = GameDeck(pool: GamePool.make(targets: []), order: .stable)
        XCTAssertNil(empty.next())
    }

    func testTargetsOnlySkipsFiller() {
        let pool = GamePool.make(targets: S.numbered(2),
                                 filler: [S.word("f", "g", age: 5)])
        var deck = GameDeck(pool: pool, order: .stable)
        let drawn = (0..<6).compactMap { _ in deck.next(targetsOnly: true)?.term }
        XCTAssertEqual(drawn, ["t0", "t1", "t0", "t1", "t0", "t1"])
    }

    func testDistractorNeverSharesMeaningAndDoesNotConsume() {
        let pool = GamePool.make(targets: [S.word("dom", "дом", age: 0), S.word("chata", "жилище, дом", age: 1),
                                           S.word("kot", "кот", age: 2), S.word("pies", "пёс", age: 3)])
        var rng = SeededGenerator(seed: 4)
        for order in [GameOrder.stable, .shuffled(seed: 3)] {
            var deck = GameDeck(pool: pool, order: order)
            for word in pool.words {
                let distractor = deck.distractor(for: word, rng: &rng)
                XCTAssertNotNil(distractor)
                if let distractor {
                    XCTAssertFalse(GameMeaning.share(word.translation, distractor.translation))
                    XCTAssertFalse(pool.isKnownPair(term: word.term, translation: distractor.translation))
                }
            }
            // Looking up distractors never advanced the prompt cursor.
            XCTAssertEqual(deck.next(targetsOnly: true) != nil, true)
        }
        var stable = GameDeck(pool: pool, order: .stable)
        XCTAssertEqual(stable.next()?.term, "dom")
    }

    func testStableDistractorScansAfterTheWordWithWrapAround() {
        let pool = S.wordGamesPool
        let deck = GameDeck(pool: pool, order: .stable)
        var rng = SeededGenerator(seed: 0)
        XCTAssertEqual(deck.distractor(for: pool.words[1], rng: &rng)?.translation, "молоко")
        XCTAssertEqual(deck.distractor(for: pool.words[7], rng: &rng)?.translation, "рыба", "wraps to the start")
    }

    func testNoDistractorWhenEverythingSharesAMeaning() {
        let pool = GamePool.make(targets: [S.word("a", "x, y", age: 0), S.word("b", "y", age: 1)])
        let deck = GameDeck(pool: pool, order: .stable)
        var rng = SeededGenerator(seed: 0)
        XCTAssertNil(deck.distractor(for: pool.words[0], rng: &rng))
    }
}
