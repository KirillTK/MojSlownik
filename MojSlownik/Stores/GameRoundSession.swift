import Foundation
import Observation

/// What the last intent did, for haptics and announcements (see `GameRoundSession.feedbackCount`).
enum GameFeedback: Equatable {
    case correct(points: Int)
    case wrong
    case timeout
    case match(points: Int)
    case mismatch
}

/// One running round, owned by the round view (like `AddWordDraft`). It builds the round, forwards user
/// intents, runs a 100 ms tick for timed kinds and reports the end exactly once. It knows nothing about
/// `GameStore`, `DailyStudyStore` or navigation, so any host can embed it.
@MainActor
@Observable
final class GameRoundSession {
    let kind: GameKind
    let config: GameConfig
    @ObservationIgnored let clock: any GameClock

    private(set) var state: GameRoundState?
    /// Set when the pool cannot make this round: no round exists and no tick runs.
    private(set) var setupError: GameSetupError?
    private(set) var feedback: GameFeedback?
    /// Increases once per answer, timeout, match and mismatch (not for select/deselect, and in Memory only
    /// for a found pair): the trigger for haptics and announcements.
    private(set) var feedbackCount = 0
    private(set) var isFinished = false
    private(set) var result: GameResult?
    /// Seconds left of a timed round, refreshed on every tick; nil without a timer.
    private(set) var remainingSeconds: TimeInterval?

    @ObservationIgnored private let onFinish: (GameResult) -> Void
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    /// Test hook: called on every tick before it is processed.
    @ObservationIgnored var tickObserver: (() -> Void)?

    init(kind: GameKind, pool: GamePool, config: GameConfig, clock: any GameClock,
         onFinish: @escaping (GameResult) -> Void) {
        self.kind = kind
        self.config = config
        self.clock = clock
        self.onFinish = onFinish
        switch kind.makeRound(pool: pool, config: config) {
        case .failure(let error):
            setupError = error
        case .success(var round):
            round.start(at: clock.now())
            state = round
            remainingSeconds = config.roundSeconds
            if kind.isTimed, config.roundSeconds != nil { startTicking() }
        }
    }

    /// The task holds `self` weakly, so a discarded session stops ticking by itself.
    private func startTicking() {
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                self.tickObserver?()
                self.tick(at: self.clock.now())
            }
        }
    }

    // MARK: Time

    /// The tick seam: the task calls it with the clock, tests call it with `ManualGameClock` times.
    func tick(at time: TimeInterval) {
        guard !isFinished, let current = state else { return }
        var next = current
        var outcome: GameFeedback?
        switch next {
        case .trueFalse(var round):
            if round.tick(at: time) == .timeout { outcome = .timeout }
            next = .trueFalse(round)
        case .timedPairs(var round):
            round.tick(at: time)
            next = .timedPairs(round)
        case .memory:
            break
        }
        if let seconds = config.roundSeconds { remainingSeconds = max(0, seconds - next.elapsed(at: time)) }
        if outcome != nil || next.isFinished || next.answerCount != current.answerCount || next.score != current.score {
            state = next
            if let outcome { record(outcome) }
            finishIfNeeded(at: time)
        }
    }

    func pause() {
        guard !isFinished, state != nil else { return }
        state?.pause(at: clock.now())
    }

    func resume() {
        guard !isFinished, state != nil else { return }
        state?.resume(at: clock.now())
    }

    /// The view disappears: stop the clock and the tick; `activate()` continues where it left off.
    func suspend() {
        pause()
        cancel()
    }

    /// The view appears (again): resume the clock and restart the tick if it was stopped.
    func activate() {
        guard !isFinished, state != nil else { return }
        resume()
        if kind.isTimed, config.roundSeconds != nil, tickTask == nil { startTicking() }
    }

    /// Stops the tick task for good (finish, abandon).
    func cancel() {
        tickTask?.cancel()
        tickTask = nil
    }

    // MARK: Intents

    /// True/false: yes or no.
    func answer(_ yes: Bool) {
        guard !isFinished, case .trueFalse(var round) = state else { return }
        let time = clock.now()
        let outcome = round.answer(yes, at: time)
        state = .trueFalse(round)
        switch outcome {
        case .correct(let points): record(.correct(points: points))
        case .wrong: record(.wrong)
        case .timeout: record(.timeout)
        case .ignored: break
        }
        finishIfNeeded(at: time)
    }

    /// Timed pairs: select a tile.
    func select(_ side: GameSide, slot: Int) {
        guard !isFinished, case .timedPairs(var round) = state else { return }
        let time = clock.now()
        let outcome = round.select(side, slot: slot, at: time)
        state = .timedPairs(round)
        switch outcome {
        case .match(let points, _, _): record(.match(points: points))
        case .mismatch: record(.mismatch)
        case .selected, .deselected, .switched, .ignored: break
        }
        finishIfNeeded(at: time)
    }

    /// Memory: flip a card.
    func flip(_ index: Int) {
        guard !isFinished, case .memory(var round) = state else { return }
        let outcome = round.flip(index)
        state = .memory(round)
        switch outcome {
        case .match: record(.match(points: 0))
        case .mismatch: feedback = .mismatch
        case .flipped, .ignored: break
        }
        finishIfNeeded(at: clock.now())
    }

    /// Memory: turns an open mismatch back down.
    func hideMismatch() {
        guard !isFinished, case .memory(var round) = state else { return }
        round.hideMismatch()
        state = .memory(round)
    }

    /// Closes the round without a result. nil (a no-op) after the round has finished, so a close in the same
    /// run-loop turn as the final tick cannot report both.
    func abandon() -> GameAbandon? {
        guard !isFinished else { return nil }
        let time = clock.now()
        let abandon = GameAbandon(kind: kind, answers: state?.answerCount ?? 0,
                                  elapsed: state?.elapsed(at: time) ?? 0)
        isFinished = true
        cancel()
        return abandon
    }

    private func record(_ outcome: GameFeedback) {
        feedback = outcome
        feedbackCount += 1
    }

    private func finishIfNeeded(at time: TimeInterval) {
        guard !isFinished, let state, state.isFinished else { return }
        isFinished = true
        cancel()
        let result = state.result(kind: kind, at: time)
        self.result = result
        remainingSeconds = config.roundSeconds.map { max(0, $0 - result.elapsed) }
        onFinish(result)
    }
}
