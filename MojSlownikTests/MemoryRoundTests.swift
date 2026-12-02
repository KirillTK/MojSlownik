import XCTest
@testable import MojSlownik

final class MemoryRoundTests: XCTestCase {
    private typealias S = GameTestSupport

    private func round(pairs: Int = 6, pool: GamePool? = nil, order: GameOrder = .stable) -> MemoryRound {
        MemoryRound(pool: pool ?? S.pool(8), config: GameConfig(roundSeconds: nil, memoryPairs: pairs, order: order))
    }

    func testTwoCardsPerPairEachWordOnceAsTermAndOnceAsTranslation() {
        for order in [GameOrder.stable, .shuffled(seed: 2)] {
            let memory = round(order: order)
            XCTAssertEqual(memory.cards.count, 12)
            let ids = Set(memory.cards.map(\.wordID))
            XCTAssertEqual(ids.count, 6)
            for id in ids {
                let sides = memory.cards.filter { $0.wordID == id }.map(\.side)
                XCTAssertEqual(Set(sides.map { "\($0)" }), ["term", "translation"])
                XCTAssertEqual(sides.count, 2)
            }
            XCTAssertEqual(memory.cards.map(\.id), Array(0..<12))
            XCTAssertTrue(memory.cards.allSatisfy { $0.state == .down })
        }
    }

    func testStableLayoutAlternatesTermAndTranslation() {
        let memory = round(pairs: 3)
        XCTAssertEqual(memory.cards.map(\.text), ["t0", "r0", "t1", "r1", "t2", "r2"])
    }

    func testFlipRules() {
        var memory = round(pairs: 3)
        XCTAssertEqual(memory.flip(0), .flipped)
        XCTAssertEqual(memory.flip(0), .ignored, "already face up")
        XCTAssertEqual(memory.flip(99), .ignored)
        XCTAssertEqual(memory.moves, 0)
        XCTAssertEqual(memory.flip(3), .mismatch(0, 3))
        XCTAssertEqual(memory.moves, 1)
        XCTAssertTrue(memory.hasOpenMismatch)
        // A third flip first turns the mismatch back down.
        XCTAssertEqual(memory.flip(1), .flipped)
        XCTAssertEqual(memory.cards[0].state, .down)
        XCTAssertEqual(memory.cards[3].state, .down)
        XCTAssertEqual(memory.cards[1].state, .up)
        XCTAssertEqual(memory.flip(0), .match)
        XCTAssertEqual(memory.moves, 2)
        XCTAssertEqual(memory.cards[0].state, .matched)
        XCTAssertEqual(memory.cards[1].state, .matched)
        XCTAssertEqual(memory.flip(0), .ignored, "matched")
        XCTAssertEqual(memory.pairsFound, 1)
    }

    func testHideMismatchTurnsCardsDown() {
        var memory = round(pairs: 3)
        memory.flip(0)
        memory.flip(2)
        memory.hideMismatch()
        XCTAssertFalse(memory.hasOpenMismatch)
        XCTAssertTrue(memory.cards.allSatisfy { $0.state == .down })
        memory.hideMismatch()
        XCTAssertEqual(memory.moves, 1)
    }

    func testFinishesWhenEveryPairIsMatchedAndScoreIsMoves() {
        var memory = round(pairs: 2)
        XCTAssertFalse(memory.isFinished)
        memory.flip(0); memory.flip(1)
        XCTAssertFalse(memory.isFinished)
        memory.flip(2); memory.flip(3)
        XCTAssertTrue(memory.isFinished)
        XCTAssertEqual(memory.score, 2)
        XCTAssertEqual(memory.flip(0), .ignored)
        let result = memory.result()
        XCTAssertEqual(result.kind, .memory)
        XCTAssertEqual(result.score, 2)
        XCTAssertEqual(result.stats, .memory(moves: 2, pairs: 2))
        XCTAssertEqual(result.stats.accuracyPercent, 100)
        XCTAssertTrue(result.correctWordIDs.isEmpty)
        XCTAssertTrue(result.missedWordIDs.isEmpty)
    }

    func testMissedIDsAreAlwaysEmpty() {
        var memory = round(pairs: 3)
        memory.flip(0); memory.flip(3)
        XCTAssertTrue(memory.missedIDs.isEmpty)
        XCTAssertTrue(memory.result().missedWordIDs.isEmpty)
    }

    func testAPoolWithoutEnoughDisjointWordsGivesBoardIncomplete() {
        var words = S.numbered(4)
        words.append(S.word("a", "same", age: 20))
        words.append(S.word("b", "same, other", age: 21))
        let pool = GamePool.make(targets: words)
        let config = GameKind.memory.defaultConfig
        XCTAssertEqual(GameKind.memory.makeRound(pool: pool, config: config).failureValue, .boardIncomplete)
        XCTAssertEqual(GameKind.memory.makeRound(pool: S.pool(5), config: config).failureValue,
                       .notEnoughWords(have: 5, need: 6))
        XCTAssertNotNil(GameKind.memory.makeRound(pool: S.pool(6), config: config).successValue)
    }

    func testCardsNeverShareAMeaning() {
        var words = S.numbered(8)
        words.append(S.word("zz", "r0, y", age: 30))
        let pool = GamePool.make(targets: words)
        for order in [GameOrder.stable, .shuffled(seed: 6)] {
            let memory = round(pool: pool, order: order)
            let unique = Dictionary(grouping: memory.cards, by: \.wordID).values.compactMap(\.first?.word)
            for (index, a) in unique.enumerated() {
                for b in unique.dropFirst(index + 1) { XCTAssertFalse(GamePool.conflict(a, b)) }
            }
        }
    }
}
