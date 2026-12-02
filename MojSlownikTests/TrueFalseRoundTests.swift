import XCTest
@testable import MojSlownik

final class TrueFalseRoundTests: XCTestCase {
    private typealias S = GameTestSupport

    private func config(limit: Int? = nil, seconds: TimeInterval? = 60, window: Bool = true,
                        order: GameOrder = .stable) -> GameConfig {
        GameConfig(roundSeconds: seconds, answerLimit: limit, order: order, answerWindowEnabled: window)
    }

    private func started(_ pool: GamePool, _ config: GameConfig) -> TrueFalseRound {
        var round = TrueFalseRound(pool: pool, config: config)
        round.start(at: 0)
        return round
    }

    /// Answers with the truth, `count` times, one second apart.
    private func answerCorrectly(_ round: inout TrueFalseRound, _ count: Int, from time: TimeInterval = 0) {
        for index in 0..<count {
            let isTrue = round.prompt?.isTrue ?? true
            round.answer(isTrue, at: time + Double(index) * 0.1)
        }
    }

    func testPinnedStableSequenceOnTheWordGamesFixture() {
        var round = started(S.wordGamesPool, config())
        func shown() -> String { "\(round.prompt!.word.term) = \(round.prompt!.shownTranslation)" }
        XCTAssertEqual(shown(), "ryba = рыба")
        XCTAssertTrue(round.prompt!.isTrue)
        round.answer(true, at: 0.1)
        XCTAssertEqual(shown(), "ser = молоко")
        XCTAssertFalse(round.prompt!.isTrue)
        round.answer(false, at: 0.2)
        XCTAssertEqual(shown(), "mleko = молоко", "using mleko as a distractor did not consume it as a prompt")
        XCTAssertTrue(round.prompt!.isTrue)
    }

    func testFalsePromptNeverShowsOwnOrKnownPairTranslation() {
        // Polysemous duplicates: «dom» is stored with two meanings and once more with one.
        let words = [S.word("dom", "дом, жилище", age: 0), S.word("dom", "дом", age: 1),
                     S.word("chata", "жилище", age: 2), S.word("kot", "кот", age: 3),
                     S.word("pies", "пёс", age: 4), S.word("ryba", "рыба", age: 5)]
        let pool = GamePool.make(targets: words)
        for order in [GameOrder.stable, .shuffled(seed: 5)] {
            var round = started(pool, config(order: order))
            for index in 0..<40 {
                let prompt = round.prompt!
                XCTAssertEqual(prompt.isTrue, pool.isKnownPair(term: prompt.word.term,
                                                               translation: prompt.shownTranslation))
                if !prompt.isTrue {
                    XCTAssertFalse(GameMeaning.share(prompt.word.translation, prompt.shownTranslation))
                }
                round.answer(prompt.isTrue, at: Double(index) * 0.1)
            }
        }
    }

    func testYesIsCorrectForASingleMeaningOfAPolysemousWord() {
        // The pool only knows one entry with two meanings; a prompt that shows one of them is true.
        let pool = GamePool.make(targets: [S.word("dom", "дом, жилище", age: 0), S.word("kot", "кот", age: 1)])
        XCTAssertTrue(pool.isKnownPair(term: "dom", translation: "дом"))
        XCTAssertTrue(pool.isKnownPair(term: "dom", translation: "жилище"))
        var round = started(pool, config())
        XCTAssertEqual(round.prompt?.shownTranslation, "дом, жилище")
        XCTAssertEqual(round.answer(true, at: 0.1), .correct(points: 10))
    }

    func testPromptsAndIDsAreTargetsOnlyAndFillerOnlyDistracts() {
        let targets = Array(S.numbered(3))
        let filler = (3..<7).map { S.word("f\($0)", "g\($0)", age: $0) }
        let pool = GamePool.make(targets: targets, filler: filler)
        var round = started(pool, config(order: .shuffled(seed: 11)))
        var sawFillerDistractor = false
        for index in 0..<30 {
            let prompt = round.prompt!
            XCTAssertTrue(pool.isTarget(prompt.word.id))
            if prompt.shownTranslation.hasPrefix("g") { sawFillerDistractor = true }
            // Wrong on purpose every third answer.
            round.answer(index % 3 == 0 ? !prompt.isTrue : prompt.isTrue, at: Double(index) * 0.1)
        }
        XCTAssertTrue(sawFillerDistractor)
        XCTAssertTrue(round.correctIDs.allSatisfy(pool.isTarget))
        XCTAssertTrue(round.missedIDs.allSatisfy(pool.isTarget))
        XCTAssertFalse(round.missedIDs.isEmpty)
    }

    func testStableTruthPatternAlternates() {
        var round = started(S.pool(8), config())
        var pattern: [Bool] = []
        for index in 0..<6 {
            pattern.append(round.prompt!.isTrue)
            round.answer(round.prompt!.isTrue, at: Double(index) * 0.1)
        }
        XCTAssertEqual(pattern, [true, false, true, false, true, false])
    }

    func testMultiplierAndPoints() {
        var round = started(S.pool(10), config())
        XCTAssertEqual(round.multiplier, 1)
        var points: [Int] = []
        for index in 0..<16 {
            if case .correct(let value) = round.answer(round.prompt!.isTrue, at: Double(index) * 0.01) {
                points.append(value)
            }
        }
        XCTAssertEqual(Array(points.prefix(8)), [10, 10, 10, 20, 20, 20, 30, 30])
        XCTAssertEqual(Array(points[9..<12]), [40, 40, 40])
        XCTAssertEqual(points.last, 50, "capped at x5")
        XCTAssertEqual(round.multiplier, 5)
        XCTAssertEqual(TrueFalseRound.multiplier(forStreak: 12), 5)
        XCTAssertEqual(TrueFalseRound.multiplier(forStreak: 100), 5)
        XCTAssertEqual(round.score, points.reduce(0, +))
    }

    func testWrongAnswerResetsStreakAndRecordsMissOnce() {
        var round = started(S.pool(10), config())
        answerCorrectly(&round, 4)
        XCTAssertEqual(round.streak, 4)
        let word = round.prompt!.word
        XCTAssertEqual(round.answer(!round.prompt!.isTrue, at: 1), .wrong)
        XCTAssertEqual(round.streak, 0)
        XCTAssertEqual(round.bestStreak, 4)
        XCTAssertEqual(round.missedIDs, [word.id])
        // Missing the same word again does not duplicate it.
        var again = started(S.pool(2), config())
        for index in 0..<6 { again.answer(!again.prompt!.isTrue, at: Double(index) * 0.1) }
        XCTAssertEqual(again.missedIDs.count, 2)
    }

    func testWindowShrinksFromFourToTheFloor() {
        XCTAssertEqual(TrueFalseRound.window(streak: 0), 4.0)
        XCTAssertEqual(TrueFalseRound.window(streak: 4), 3.0)
        XCTAssertEqual(TrueFalseRound.window(streak: 10), 1.5)
        XCTAssertEqual(TrueFalseRound.window(streak: 50), 1.5)
        XCTAssertEqual(TrueFalseRound.window(streak: 2, startLevel: 2), 3.0)
    }

    func testExpiryCountsAsAMissOnlyWhenTheWindowIsEnabled() {
        var enabled = started(S.pool(8), config())
        let word = enabled.prompt!.word
        XCTAssertEqual(enabled.tick(at: 3.9), .ignored)
        XCTAssertEqual(enabled.tick(at: 4.0), .timeout)
        XCTAssertEqual(enabled.missedIDs, [word.id])
        XCTAssertEqual(enabled.answers, 1)
        XCTAssertEqual(enabled.streak, 0)
        XCTAssertNotEqual(enabled.prompt?.word.id, word.id)

        var disabled = started(S.pool(8), config(window: false))
        XCTAssertEqual(disabled.tick(at: 30), .ignored)
        XCTAssertTrue(disabled.missedIDs.isEmpty)
        XCTAssertNil(disabled.windowRemaining(at: 30))
    }

    func testLateAnswerAfterTheWindowIsATimeout() {
        var round = started(S.pool(8), config())
        XCTAssertEqual(round.answer(true, at: 4.5), .timeout)
        XCTAssertEqual(round.missedIDs.count, 1)
    }

    func testRoundEndsAtSixtySecondsAndDropsTheOpenPrompt() {
        var round = started(S.pool(8), config(window: false))
        round.answer(round.prompt!.isTrue, at: 10)
        XCTAssertEqual(round.answers, 1)
        round.tick(at: 59.9)
        XCTAssertFalse(round.isFinished)
        round.tick(at: 60)
        XCTAssertTrue(round.isFinished)
        XCTAssertNil(round.prompt)
        XCTAssertEqual(round.answers, 1, "the pending prompt is not counted")
        XCTAssertEqual(round.result().elapsed, 60)
    }

    func testAnswerLimitEndsTheRoundAndLaterAnswersAreIgnored() {
        var round = started(S.pool(8), config(limit: 3))
        answerCorrectly(&round, 3)
        XCTAssertTrue(round.isFinished)
        let score = round.score
        XCTAssertEqual(round.answer(true, at: 1), .ignored)
        XCTAssertEqual(round.tick(at: 100), .ignored)
        XCTAssertEqual(round.score, score)
        XCTAssertEqual(round.answers, 3)
    }

    func testPauseDoesNotConsumeTime() {
        var round = started(S.pool(8), config())
        round.pause(at: 2)
        XCTAssertTrue(round.isPaused)
        XCTAssertEqual(round.tick(at: 100), .ignored)
        XCTAssertEqual(round.answer(true, at: 100), .ignored)
        round.resume(at: 100)
        XCTAssertEqual(round.elapsed(at: 101), 3, accuracy: 0.0001)
        XCTAssertEqual(round.windowRemaining(at: 101)!, 1, accuracy: 0.0001)
        XCTAssertEqual(round.tick(at: 101.9), .ignored)
        XCTAssertEqual(round.tick(at: 102), .timeout)
    }

    func testStatsAndAccuracy() {
        var round = started(S.pool(8), config())
        answerCorrectly(&round, 3)
        round.answer(!round.prompt!.isTrue, at: 1)
        let result = round.result()
        XCTAssertEqual(result.stats, .trueFalse(answers: 4, correct: 3, bestStreak: 3, maxMultiplier: 1))
        XCTAssertEqual(result.stats.accuracyPercent, 75)
        XCTAssertEqual(result.stats.answerCount, 4)
        XCTAssertEqual(result.kind, .trueFalse)
        XCTAssertEqual(result.correctWordIDs.count, 3)
        XCTAssertEqual(result.missedWordIDs.count, 1)
    }

    func testMaxMultiplierTracksTheBestPayout() {
        var round = started(S.pool(10), config())
        answerCorrectly(&round, 7)
        XCTAssertEqual(round.result().stats, .trueFalse(answers: 7, correct: 7, bestStreak: 7, maxMultiplier: 3))
    }

    func testAnswersBeforeStartAreIgnored() {
        var round = TrueFalseRound(pool: S.pool(8), config: config())
        XCTAssertNil(round.prompt)
        XCTAssertEqual(round.answer(true, at: 0), .ignored)
    }
}
