import Foundation

/// True/false: "term = translation", answer yes or no. The answer window shrinks with the streak and the
/// multiplier grows with it. A value type; every time is passed in (`GameClock` seconds).
struct TrueFalseRound {
    struct Prompt: Equatable {
        let word: GameWord
        let shownTranslation: String
        /// Whether the shown translation is a known pair of the term (meaning-set check).
        let isTrue: Bool
    }

    enum Feedback: Equatable {
        case correct(points: Int)
        case wrong
        case timeout
        /// Finished, paused or not started: nothing changed.
        case ignored
    }

    private let pool: GamePool
    private var deck: GameDeck
    private let config: GameConfig
    private var distractorRNG: SeededGenerator
    private var truthRNG: SeededGenerator
    private var promptIndex = 0

    private(set) var prompt: Prompt?
    private(set) var score = 0
    private(set) var streak = 0
    private(set) var bestStreak = 0
    private(set) var maxMultiplier = 1
    private(set) var answers = 0
    private(set) var correct = 0
    private(set) var missedIDs: [UUID] = []
    private(set) var correctIDs: [UUID] = []
    private(set) var isFinished = false

    private var elapsedBefore: TimeInterval = 0
    private var runningSince: TimeInterval?
    private var promptStartElapsed: TimeInterval = 0

    init(pool: GamePool, config: GameConfig) {
        self.pool = pool
        self.config = config
        deck = GameDeck(pool: pool, order: config.order)
        let seed = config.order.seed ?? 0
        distractorRNG = SeededGenerator(seed: seed &+ 1)
        truthRNG = SeededGenerator(seed: seed &+ 2)
    }

    var multiplier: Int { Self.multiplier(forStreak: streak) }
    var isPaused: Bool { runningSince == nil && !isFinished && started }
    private var started = false

    static func multiplier(forStreak streak: Int) -> Int { min(5, 1 + max(0, streak) / 3) }

    /// Seconds the current prompt may stay open.
    static func window(streak: Int, startLevel: Int = 0) -> TimeInterval {
        max(1.5, 4.0 - 0.25 * Double(startLevel + streak))
    }

    var window: TimeInterval { Self.window(streak: streak, startLevel: config.startLevel) }

    /// Running time of the round (paused intervals excluded).
    func elapsed(at time: TimeInterval) -> TimeInterval {
        elapsedBefore + (runningSince.map { max(0, time - $0) } ?? 0)
    }

    /// Seconds left of the current prompt's window; nil when the window is off or nothing is open.
    func windowRemaining(at time: TimeInterval) -> TimeInterval? {
        guard config.answerWindowEnabled, prompt != nil, !isFinished else { return nil }
        return max(0, window - (elapsed(at: time) - promptStartElapsed))
    }

    mutating func start(at time: TimeInterval) {
        guard !started else { return }
        started = true
        runningSince = time
        promptStartElapsed = 0
        showNextPrompt(at: time)
    }

    mutating func pause(at time: TimeInterval) {
        guard let since = runningSince else { return }
        elapsedBefore += max(0, time - since)
        runningSince = nil
    }

    mutating func resume(at time: TimeInterval) {
        guard started, !isFinished, runningSince == nil else { return }
        runningSince = time
    }

    /// Ends the round at the time limit (a pending prompt is dropped) and expires an open window.
    /// Returns `.timeout` when the window expired.
    @discardableResult
    mutating func tick(at time: TimeInterval) -> Feedback {
        guard started, !isFinished, runningSince != nil else { return .ignored }
        if endIfTimeUp(at: time) { return .ignored }
        if let remaining = windowRemaining(at: time), remaining <= 0 {
            return registerMiss(at: time, timeout: true)
        }
        return .ignored
    }

    @discardableResult
    mutating func answer(_ yes: Bool, at time: TimeInterval) -> Feedback {
        guard started, !isFinished, runningSince != nil, let prompt else { return .ignored }
        if endIfTimeUp(at: time) { return .ignored }
        if let remaining = windowRemaining(at: time), remaining <= 0 {
            return registerMiss(at: time, timeout: true)
        }
        if yes == prompt.isTrue {
            let points = 10 * multiplier
            maxMultiplier = max(maxMultiplier, multiplier)
            score += points
            streak += 1
            bestStreak = max(bestStreak, streak)
            answers += 1
            correct += 1
            if pool.isTarget(prompt.word.id), !correctIDs.contains(prompt.word.id) {
                correctIDs.append(prompt.word.id)
            }
            advance(at: time)
            return .correct(points: points)
        }
        return registerMiss(at: time, timeout: false)
    }

    private mutating func registerMiss(at time: TimeInterval, timeout: Bool) -> Feedback {
        if let word = prompt?.word, pool.isTarget(word.id), !missedIDs.contains(word.id) {
            missedIDs.append(word.id)
        }
        streak = 0
        answers += 1
        advance(at: time)
        return timeout ? .timeout : .wrong
    }

    private mutating func advance(at time: TimeInterval) {
        if let limit = config.answerLimit, answers >= limit {
            finish(at: time)
            return
        }
        promptStartElapsed = elapsed(at: time)
        showNextPrompt(at: time)
    }

    private mutating func endIfTimeUp(at time: TimeInterval) -> Bool {
        guard let seconds = config.roundSeconds, elapsed(at: time) >= seconds else { return false }
        finish(at: time)
        return true
    }

    private mutating func finish(at time: TimeInterval) {
        pause(at: time)
        if let seconds = config.roundSeconds { elapsedBefore = min(elapsedBefore, seconds) }
        isFinished = true
        prompt = nil
    }

    private mutating func showNextPrompt(at time: TimeInterval) {
        guard let word = deck.next(targetsOnly: true) else {
            finish(at: time)
            return
        }
        let wantsTrue: Bool
        switch config.order {
        case .stable: wantsTrue = promptIndex % 2 == 0
        case .shuffled: wantsTrue = Bool.random(using: &truthRNG)
        }
        promptIndex += 1
        var shown = word.translation
        if !wantsTrue, let other = deck.distractor(for: word, rng: &distractorRNG) { shown = other.translation }
        prompt = Prompt(word: word, shownTranslation: shown,
                        isTrue: pool.isKnownPair(term: word.term, translation: shown))
    }

    func result(kind: GameKind = .trueFalse, at time: TimeInterval? = nil) -> GameResult {
        GameResult(kind: kind, score: score,
                   stats: .trueFalse(answers: answers, correct: correct, bestStreak: bestStreak,
                                     maxMultiplier: maxMultiplier),
                   correctWordIDs: correctIDs, missedWordIDs: missedIDs,
                   elapsed: time.map { elapsed(at: $0) } ?? elapsedBefore)
    }
}
