import XCTest
@testable import MojSlownik

@MainActor
final class GameRoundSessionTests: XCTestCase {
    private typealias S = GameTestSupport

    private var finished: [GameResult] = []

    private func session(_ kind: GameKind, pool: GamePool? = nil, limit: Int? = nil, window: Bool = false,
                         clock: ManualGameClock = ManualGameClock()) -> GameRoundSession {
        var config = kind.defaultConfig
        config.order = .stable
        config.answerLimit = limit
        config.answerWindowEnabled = window
        return GameRoundSession(kind: kind, pool: pool ?? S.pool(8), config: config, clock: clock) { [unowned self] in
            finished.append($0)
        }
    }

    func testOnFinishOnceWithAnIntentEndingTheRound() {
        let session = session(.trueFalse, limit: 2)
        session.answer(true)
        XCTAssertTrue(finished.isEmpty)
        session.answer(false)
        XCTAssertEqual(finished.count, 1)
        XCTAssertTrue(session.isFinished)
        session.answer(true)
        session.tick(at: 100)
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(finished.first?.stats.answerCount, 2)
    }

    func testOnFinishOnceWithATickEndingTheRound() {
        let session = session(.trueFalse)
        session.tick(at: 59.9)
        XCTAssertFalse(session.isFinished)
        XCTAssertEqual(session.remainingSeconds!, 0.1, accuracy: 0.0001)
        session.tick(at: 60)
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(session.result?.elapsed, 60)
        XCTAssertEqual(session.remainingSeconds, 0)
    }

    func testATickAndAnIntentInTheSameTurnFinishOnce() {
        let clock = ManualGameClock()
        let session = session(.trueFalse, clock: clock)
        clock.set(60)
        session.tick(at: 60)
        session.answer(true)
        session.tick(at: 61)
        XCTAssertEqual(finished.count, 1)
    }

    func testPauseAndResumeKeepTheRemainingTime() {
        let clock = ManualGameClock()
        let session = session(.timedPairs, clock: clock)
        clock.set(10)
        session.pause()
        clock.advance(by: 30)
        session.resume()
        clock.advance(by: 49)
        session.tick(at: clock.now())
        XCTAssertFalse(session.isFinished)
        XCTAssertEqual(session.remainingSeconds!, 1, accuracy: 0.0001)
        clock.advance(by: 1)
        session.tick(at: clock.now())
        XCTAssertTrue(session.isFinished)
    }

    func testCancelStopsTheTickTask() async throws {
        let session = session(.trueFalse)
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertGreaterThan(ticks, 0, "the task ticks while running")
        session.cancel()
        let after = ticks
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(ticks, after)
        withExtendedLifetime(session) {}
    }

    func testFinishStopsTheTickTask() async throws {
        let session = session(.trueFalse, limit: 1)
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        session.answer(true)
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(ticks, 0)
    }

    func testMemoryStartsNoTickTask() async throws {
        let session = session(.memory)
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(ticks, 0)
        XCTAssertNil(session.remainingSeconds)
    }

    func testFeedbackCountTracksAnswersTimeoutsMatchesAndMismatches() {
        let tf = session(.trueFalse, window: true)
        tf.answer(true)
        XCTAssertEqual(tf.feedbackCount, 1)
        XCTAssertEqual(tf.feedback, .correct(points: 10))
        tf.answer(true)
        XCTAssertEqual(tf.feedbackCount, 2)
        XCTAssertEqual(tf.feedback, .wrong)
        tf.tick(at: 5)
        XCTAssertEqual(tf.feedbackCount, 3)
        XCTAssertEqual(tf.feedback, .timeout)

        let pairs = session(.timedPairs)
        pairs.select(.term, slot: 0)
        pairs.select(.term, slot: 0)
        pairs.select(.term, slot: 1)
        XCTAssertEqual(pairs.feedbackCount, 0, "select, deselect and switch give no feedback")
        pairs.select(.translation, slot: 1)
        XCTAssertEqual(pairs.feedbackCount, 1)
        guard case .match = pairs.feedback else { return XCTFail() }
        pairs.select(.term, slot: 0)
        pairs.select(.translation, slot: 3)
        XCTAssertEqual(pairs.feedbackCount, 2)
        XCTAssertEqual(pairs.feedback, .mismatch)
    }

    func testMemoryFeedbackOnlyForAFoundPair() {
        let memory = session(.memory, pool: S.pool(8))
        memory.flip(0)
        memory.flip(2)
        XCTAssertEqual(memory.feedbackCount, 0)
        memory.flip(0)
        memory.flip(1)
        XCTAssertEqual(memory.feedbackCount, 1)
        memory.hideMismatch()
    }

    func testTickDrivenTimeoutCountsFeedbackOnce() {
        let session = session(.trueFalse, window: true)
        session.tick(at: 4)
        session.tick(at: 4.05)
        XCTAssertEqual(session.feedbackCount, 1)
    }

    func testAbandonWhilePlayingReturnsAbandonAndNeverFinishes() {
        let clock = ManualGameClock()
        let session = session(.trueFalse, clock: clock)
        session.answer(true)
        clock.set(12)
        let abandon = session.abandon()
        XCTAssertEqual(abandon, GameAbandon(kind: .trueFalse, answers: 1, elapsed: 12))
        XCTAssertTrue(finished.isEmpty)
        session.answer(true)
        session.tick(at: 100)
        XCTAssertTrue(finished.isEmpty)
        XCTAssertNil(session.abandon())
    }

    func testAbandonAfterFinishIsANoOp() {
        let session = session(.trueFalse, limit: 1)
        session.answer(true)
        XCTAssertEqual(finished.count, 1)
        XCTAssertNil(session.abandon())
        XCTAssertEqual(finished.count, 1)
    }

    func testAnUnplayablePoolSetsSetupErrorAndStartsNoTask() async throws {
        let session = session(.timedPairs, pool: S.pool(3))
        XCTAssertEqual(session.setupError, .notEnoughWords(have: 3, need: 6))
        XCTAssertNil(session.state)
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(ticks, 0)
        session.answer(true)
        session.select(.term, slot: 0)
        session.flip(0)
        XCTAssertTrue(finished.isEmpty)
    }

    func testMemoryRoundFinishesThroughFlips() {
        var config = GameKind.memory.defaultConfig
        config.order = .stable
        config.memoryPairs = 2
        let session = GameRoundSession(kind: .memory, pool: S.pool(8), config: config, clock: ManualGameClock()) { [unowned self] in
            finished.append($0)
        }
        session.flip(0); session.flip(1); session.flip(2); session.flip(3)
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(finished.first?.score, 2)
    }
}

@MainActor
final class GameRoundSessionLifecycleTests: XCTestCase {
    func testSuspendPausesAndStopsTheTickAndActivateContinues() async throws {
        let clock = ManualGameClock()
        var config = GameKind.trueFalse.defaultConfig
        config.order = .stable
        config.answerWindowEnabled = false
        let session = GameRoundSession(kind: .trueFalse, pool: GameTestSupport.pool(8), config: config,
                                       clock: clock) { _ in }
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        clock.set(10)
        session.suspend()
        clock.advance(by: 30)
        let after = ticks
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(ticks, after, "no ticks while suspended")
        session.activate()
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertGreaterThan(ticks, after, "the tick restarted")
        clock.advance(by: 49)
        session.tick(at: clock.now())
        XCTAssertFalse(session.isFinished, "the suspended 30 s did not count")
        XCTAssertEqual(session.remainingSeconds!, 1, accuracy: 0.0001)
    }

    func testActivateAfterAbandonDoesNotRestartTheTick() async throws {
        let session = GameRoundSession(kind: .trueFalse, pool: GameTestSupport.pool(8),
                                       config: GameKind.trueFalse.defaultConfig, clock: ManualGameClock()) { _ in }
        var ticks = 0
        session.tickObserver = { ticks += 1 }
        XCTAssertNotNil(session.abandon())
        session.activate()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(ticks, 0)
    }
}
