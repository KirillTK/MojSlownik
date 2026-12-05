import XCTest
@testable import Remember

final class TimedPairsRoundTests: XCTestCase {
    private typealias S = GameTestSupport

    private func started(_ pool: GamePool, seconds: TimeInterval? = 60, limit: Int? = nil,
                         order: GameOrder = .stable) -> TimedPairsRound {
        var round = TimedPairsRound(pool: pool, config: GameConfig(roundSeconds: seconds, answerLimit: limit,
                                                                  order: order))
        round.start(at: 0)
        return round
    }

    /// Matches the term in `termSlot` with its translation, wherever that sits.
    @discardableResult
    private func match(_ round: inout TimedPairsRound, termSlot: Int, at time: TimeInterval) -> TimedPairsRound.Outcome {
        let id = round.terms[termSlot].wordID
        let slot = round.translations.firstIndex { $0.wordID == id }!
        round.select(.term, slot: termSlot, at: time)
        return round.select(.translation, slot: slot, at: time)
    }

    private func assertUniqueBoard(_ round: TimedPairsRound, file: StaticString = #filePath, line: UInt = #line) {
        let terms = round.terms.map { Word.normalizedText($0.text) }
        let translations = round.translations.map { Word.normalizedText($0.text) }
        XCTAssertEqual(Set(terms).count, terms.count, file: file, line: line)
        XCTAssertEqual(Set(translations).count, translations.count, file: file, line: line)
        XCTAssertEqual(Set(round.terms.map(\.wordID)), Set(round.translations.map(\.wordID)), file: file, line: line)
    }

    func testInitialBoardHasFiveUniqueTermsAndTranslations() {
        for order in [GameOrder.stable, .shuffled(seed: 3)] {
            let round = started(S.pool(9), order: order)
            XCTAssertEqual(round.terms.count, 5)
            XCTAssertEqual(round.translations.count, 5)
            assertUniqueBoard(round)
        }
        let stable = started(S.pool(9))
        XCTAssertEqual(stable.terms.map(\.text), ["t0", "t1", "t2", "t3", "t4"])
        XCTAssertEqual(stable.translations.map(\.text), ["r0", "r1", "r2", "r3", "r4"])
        let shuffled = started(S.pool(9), order: .shuffled(seed: 1))
        XCTAssertEqual(Set(shuffled.translations.map(\.wordID)), Set(shuffled.terms.map(\.wordID)))
    }

    func testSelectionTransitions() {
        var round = started(S.pool(8))
        XCTAssertEqual(round.select(.term, slot: 0, at: 0), .selected)
        XCTAssertEqual(round.selectedTerm, 0)
        XCTAssertEqual(round.select(.term, slot: 0, at: 0), .deselected)
        XCTAssertNil(round.selectedTerm)
        XCTAssertEqual(round.select(.term, slot: 0, at: 0), .selected)
        XCTAssertEqual(round.select(.term, slot: 1, at: 0), .switched)
        XCTAssertEqual(round.selectedTerm, 1)
        XCTAssertEqual(round.select(.translation, slot: 3, at: 0), .mismatch(penalty: 50, termSlot: 1, translationSlot: 3))
        XCTAssertNil(round.selectedTerm)
        XCTAssertNil(round.selectedTranslation)
        XCTAssertEqual(round.select(.term, slot: 9, at: 0), .ignored)
    }

    func testMatchPointsAtDifferentSpeeds() {
        var instant = started(S.pool(8))
        XCTAssertEqual(match(&instant, termSlot: 0, at: 0), .match(points: 100, termSlot: 0, translationSlot: 0))
        XCTAssertEqual(instant.score, 100)
        var slow = started(S.pool(8))
        XCTAssertEqual(match(&slow, termSlot: 0, at: 5), .match(points: 50, termSlot: 0, translationSlot: 0))
        var late = started(S.pool(8))
        guard case .match(let points, _, _) = match(&late, termSlot: 0, at: 40) else { return XCTFail() }
        XCTAssertEqual(points, 50)
        var partial = started(S.pool(8))
        guard case .match(let half, _, _) = match(&partial, termSlot: 0, at: 2.5) else { return XCTFail() }
        XCTAssertEqual(half, 75)
        XCTAssertEqual(TimedPairsRound.points(secondsSincePrevious: 1, window: 5), 90)
    }

    func testSpeedIsMeasuredFromThePreviousMatch() {
        var round = started(S.pool(8))
        match(&round, termSlot: 0, at: 4)
        guard case .match(let points, _, _) = match(&round, termSlot: 1, at: 4.5) else { return XCTFail() }
        XCTAssertEqual(points, 50 + 45)
        XCTAssertEqual(round.averagePairSeconds, 2.25, accuracy: 0.0001)
        XCTAssertEqual(round.matches, 2)
    }

    func testWindowShrinksAfterFiveMatches() {
        XCTAssertEqual(TimedPairsRound.window(matches: 0), 5)
        XCTAssertEqual(TimedPairsRound.window(matches: 4), 5)
        XCTAssertEqual(TimedPairsRound.window(matches: 5), 4)
        XCTAssertEqual(TimedPairsRound.window(matches: 10), 3)
        XCTAssertEqual(TimedPairsRound.window(matches: 100), 2)
    }

    func testMismatchCostsFiftyWithFloorAtZeroAndMarksTheTermWord() {
        var round = started(S.pool(8))
        let word = round.terms[0].word
        round.select(.term, slot: 0, at: 0)
        XCTAssertEqual(round.select(.translation, slot: 1, at: 0), .mismatch(penalty: 50, termSlot: 0, translationSlot: 1))
        XCTAssertEqual(round.score, 0)
        XCTAssertEqual(round.mistakes, 1)
        XCTAssertEqual(round.missedIDs, [word.id])
        match(&round, termSlot: 2, at: 0)
        XCTAssertEqual(round.score, 100)
        round.select(.term, slot: 0, at: 0)
        round.select(.translation, slot: 1, at: 0)
        XCTAssertEqual(round.score, 50)
        XCTAssertEqual(round.missedIDs, [word.id], "the same word is recorded once")
    }

    func testReplacementIsAnOffBoardWord() {
        var round = started(S.pool(8))
        let before = Set(round.terms.map(\.wordID))
        match(&round, termSlot: 2, at: 0)
        let added = Set(round.terms.map(\.wordID)).subtracting(before)
        XCTAssertEqual(added.count, 1)
        XCTAssertEqual(round.terms.first { added.contains($0.wordID) }?.text, "t5")
        XCTAssertEqual(Set(round.translations.map(\.wordID)), Set(round.terms.map(\.wordID)))
        assertUniqueBoard(round)
    }

    func testNewPairNeverSharesARow() {
        for order in [GameOrder.stable, .shuffled(seed: 5)] {
            var round = started(S.pool(12), seconds: nil, order: order)
            for index in 0..<30 {
                let before = Set(round.terms.map(\.wordID))
                match(&round, termSlot: index % 5, at: 0)
                guard let row = round.terms.firstIndex(where: { !before.contains($0.wordID) }) else { continue }
                let id = round.terms[row].wordID
                XCTAssertNotEqual(round.translations.firstIndex { $0.wordID == id }, row, "match \(index)")
                assertUniqueBoard(round)
            }
        }
    }

    func testNewPairDoesNotAlwaysLandInTheFreedSlots() {
        // Feedback: tapping the same two slots after every match scored without reading.
        var round = started(S.pool(12), seconds: nil, order: .shuffled(seed: 3))
        var sameSlots = 0
        for _ in 0..<20 {
            let id = round.terms[0].wordID
            let translationSlot = round.translations.firstIndex { $0.wordID == id }!
            let before = Set(round.terms.map(\.wordID))
            match(&round, termSlot: 0, at: 0)
            let newID = round.terms.first { !before.contains($0.wordID) }?.wordID
            if round.terms[0].wordID == newID, round.translations[translationSlot].wordID == newID { sameSlots += 1 }
        }
        XCTAssertLessThan(sameSlots, 5)
    }

    func testRefillPlacementIsDeterministic() {
        for order in [GameOrder.stable, .shuffled(seed: 9)] {
            let pool = S.pool(12)
            var a = started(pool, seconds: nil, order: order)
            var b = started(pool, seconds: nil, order: order)
            for _ in 0..<15 {
                match(&a, termSlot: 0, at: 0)
                match(&b, termSlot: 0, at: 0)
            }
            XCTAssertEqual(a.terms, b.terms)
            XCTAssertEqual(a.translations, b.translations)
        }
    }

    func testASixWordPoolCyclesWithoutBoardDuplicates() {
        var round = started(S.pool(6), seconds: nil)
        for index in 0..<40 {
            let slot = index % 5
            match(&round, termSlot: slot, at: 0)
            XCTAssertFalse(round.isFinished)
            assertUniqueBoard(round)
        }
        XCTAssertEqual(round.matches, 40)
    }

    func testRoundEndsAtSixtySecondsAndAtTheAnswerLimit() {
        var timed = started(S.pool(8))
        timed.tick(at: 59.9)
        XCTAssertFalse(timed.isFinished)
        timed.tick(at: 60)
        XCTAssertTrue(timed.isFinished)
        XCTAssertEqual(timed.select(.term, slot: 0, at: 61), .ignored)
        XCTAssertEqual(timed.result().elapsed, 60)

        var limited = started(S.pool(8), limit: 2)
        match(&limited, termSlot: 0, at: 1)
        XCTAssertFalse(limited.isFinished)
        match(&limited, termSlot: 1, at: 2)
        XCTAssertTrue(limited.isFinished)
        XCTAssertEqual(limited.select(.term, slot: 0, at: 3), .ignored)
        XCTAssertEqual(limited.matches, 2)
    }

    func testSelectionAfterTheTimeLimitEndsTheRound() {
        var round = started(S.pool(8))
        XCTAssertEqual(round.select(.term, slot: 0, at: 70), .ignored)
        XCTAssertTrue(round.isFinished)
    }

    func testPauseDoesNotConsumeTime() {
        var round = started(S.pool(8))
        round.pause(at: 10)
        XCTAssertEqual(round.select(.term, slot: 0, at: 500), .ignored)
        round.resume(at: 500)
        round.tick(at: 549.9)
        XCTAssertFalse(round.isFinished)
        round.tick(at: 550)
        XCTAssertTrue(round.isFinished)
    }

    func testABoardNeverShowsTwoItemsSharingAMeaning() {
        var words = (0..<6).map { S.word("t\($0)", "r\($0)", age: $0) }
        words.append(S.word("x1", "r0, extra", age: 10))
        words.append(S.word("t2", "other", age: 11))
        let pool = GamePool.make(targets: words)
        for order in [GameOrder.stable, .shuffled(seed: 8)] {
            var round = started(pool, seconds: nil, order: order)
            for index in 0..<25 {
                for (i, a) in round.boardWords.enumerated() {
                    for b in round.boardWords.dropFirst(i + 1) {
                        XCTAssertFalse(GamePool.conflict(a, b))
                    }
                }
                match(&round, termSlot: index % 5, at: 0)
            }
        }
    }

    func testRefillsFromFillerAreNeverReportedAsMissedOrCorrect() {
        let targets = S.numbered(5)
        let filler = (5..<8).map { S.word("f\($0)", "g\($0)", age: $0) }
        let pool = GamePool.make(targets: targets, filler: filler)
        var round = started(pool, seconds: nil)
        match(&round, termSlot: 0, at: 0)
        let fillerSlot = round.terms.firstIndex { $0.text.hasPrefix("f") }
        XCTAssertNotNil(fillerSlot, "targets are used up, so the refill is filler")
        guard let slot = fillerSlot else { return }
        // Mismatch on the filler tile: the filler word is not reported.
        let wrong = round.translations.firstIndex { $0.wordID != round.terms[slot].wordID }!
        round.select(.term, slot: slot, at: 0)
        round.select(.translation, slot: wrong, at: 0)
        XCTAssertTrue(round.missedIDs.isEmpty)
        match(&round, termSlot: slot, at: 0)
        XCTAssertEqual(round.correctIDs.count, 1)
        XCTAssertTrue(round.correctIDs.allSatisfy(pool.isTarget))
    }

    func testResultCarriesStats() {
        var round = started(S.pool(8))
        match(&round, termSlot: 0, at: 1)
        round.select(.term, slot: 1, at: 1)
        round.select(.translation, slot: 2, at: 1)
        let result = round.result()
        XCTAssertEqual(result.kind, .timedPairs)
        XCTAssertEqual(result.stats, .timedPairs(matches: 1, mistakes: 1, averagePairSeconds: 1))
        XCTAssertEqual(result.stats.accuracyPercent, 50)
        XCTAssertEqual(result.score, 90 - 50)
    }

    func testMakeRoundOnAnUnplayablePoolFailsWithoutABoard() {
        XCTAssertEqual(GameKind.timedPairs.makeRound(pool: S.pool(5), config: GameKind.timedPairs.defaultConfig).failureValue,
                       .notEnoughWords(have: 5, need: 6))
        var polysemous = S.numbered(4)
        polysemous.append(S.word("a", "same", age: 20))
        polysemous.append(S.word("b", "same, other", age: 21))
        XCTAssertEqual(GameKind.timedPairs.makeRound(pool: .make(targets: polysemous),
                                                     config: GameKind.timedPairs.defaultConfig).failureValue,
                       .boardIncomplete)
        XCTAssertNotNil(GameKind.timedPairs.makeRound(pool: S.pool(6), config: GameKind.timedPairs.defaultConfig)
            .successValue)
    }
}
