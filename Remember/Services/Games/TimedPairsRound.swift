import Foundation

enum GameSide: Equatable {
    case term, translation
}

/// Timed pairs: two columns of 5 (terms left, translations right). A match scores 50 plus a speed bonus
/// and a new word comes in at random slots, never in one row (tiles there move into the freed slots, so
/// tapping the same two slots is no strategy); a mismatch costs 50. A value type; every time is passed in.
struct TimedPairsRound {
    struct Tile: Equatable {
        let word: GameWord
        let side: GameSide

        var wordID: UUID { word.id }
        var text: String { side == .term ? word.term : word.translation }
    }

    enum Outcome: Equatable {
        case selected
        case deselected
        /// Another tile of the same column was selected instead.
        case switched
        case match(points: Int, termSlot: Int, translationSlot: Int)
        case mismatch(penalty: Int, termSlot: Int, translationSlot: Int)
        /// Finished, paused, not started or out of range: nothing changed.
        case ignored
    }

    static let mismatchPenalty = 50

    private let pool: GamePool
    private var deck: GameDeck
    private let config: GameConfig
    private var placement: SeededGenerator

    /// Slot i of the term column and slot j of the translation column; always `boardSize` tiles each
    /// while the round runs.
    private(set) var terms: [Tile] = []
    private(set) var translations: [Tile] = []
    private(set) var selectedTerm: Int?
    private(set) var selectedTranslation: Int?
    private(set) var score = 0
    private(set) var matches = 0
    private(set) var mistakes = 0
    private(set) var missedIDs: [UUID] = []
    private(set) var correctIDs: [UUID] = []
    private(set) var isFinished = false

    private var started = false
    private var elapsedBefore: TimeInterval = 0
    private var runningSince: TimeInterval?
    private var lastMatchElapsed: TimeInterval = 0
    private var totalPairSeconds: TimeInterval = 0

    init(pool: GamePool, config: GameConfig) {
        self.pool = pool
        self.config = config
        placement = SeededGenerator(seed: config.order.seed.map { $0 &+ 7 } ?? 0)
        deck = GameDeck(pool: pool, order: config.order)
        buildBoard()
    }

    private mutating func buildBoard() {
        let size = GameRules.timedPairsBoardSize
        var board: [GameWord] = []
        while board.count < size, let word = deck.next(conflictingWith: board) { board.append(word) }
        if board.count < size { board = pool.disjointSelection(count: size) }
        guard board.count == size else {
            isFinished = true
            return
        }
        terms = board.map { Tile(word: $0, side: .term) }
        var right = board.map { Tile(word: $0, side: .translation) }
        if case .shuffled(let seed) = config.order {
            var generator = SeededGenerator(seed: seed &+ 3)
            right.shuffle(using: &generator)
        }
        translations = right
    }

    var boardWords: [GameWord] { terms.map(\.word) }
    var isPaused: Bool { started && !isFinished && runningSince == nil }
    var answers: Int { matches + mistakes }

    var averagePairSeconds: Double { matches == 0 ? 0 : totalPairSeconds / Double(matches) }

    /// Seconds a match may take before the speed bonus is gone.
    static func window(matches: Int, startLevel: Int = 0) -> TimeInterval {
        max(2, 5 - Double(startLevel + matches / 5))
    }

    static func points(secondsSincePrevious seconds: TimeInterval, window: TimeInterval) -> Int {
        50 + Int((50 * max(0, 1 - seconds / window)).rounded(.down))
    }

    func elapsed(at time: TimeInterval) -> TimeInterval {
        elapsedBefore + (runningSince.map { max(0, time - $0) } ?? 0)
    }

    mutating func start(at time: TimeInterval) {
        guard !started, !isFinished else { return }
        started = true
        runningSince = time
        lastMatchElapsed = 0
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

    /// Ends the round at the time limit.
    mutating func tick(at time: TimeInterval) {
        guard started, !isFinished, runningSince != nil else { return }
        _ = endIfTimeUp(at: time)
    }

    @discardableResult
    mutating func select(_ side: GameSide, slot: Int, at time: TimeInterval) -> Outcome {
        guard started, !isFinished, runningSince != nil, terms.indices.contains(slot),
              translations.indices.contains(slot) else { return .ignored }
        if endIfTimeUp(at: time) { return .ignored }
        switch side {
        case .term:
            if selectedTerm == slot { selectedTerm = nil; return .deselected }
            let switched = selectedTerm != nil
            selectedTerm = slot
            if let other = selectedTranslation { return resolve(termSlot: slot, translationSlot: other, at: time) }
            return switched ? .switched : .selected
        case .translation:
            if selectedTranslation == slot { selectedTranslation = nil; return .deselected }
            let switched = selectedTranslation != nil
            selectedTranslation = slot
            if let other = selectedTerm { return resolve(termSlot: other, translationSlot: slot, at: time) }
            return switched ? .switched : .selected
        }
    }

    private mutating func resolve(termSlot: Int, translationSlot: Int, at time: TimeInterval) -> Outcome {
        selectedTerm = nil
        selectedTranslation = nil
        let term = terms[termSlot]
        guard term.wordID == translations[translationSlot].wordID else {
            mistakes += 1
            score = max(0, score - Self.mismatchPenalty)
            if pool.isTarget(term.wordID), !missedIDs.contains(term.wordID) { missedIDs.append(term.wordID) }
            return .mismatch(penalty: Self.mismatchPenalty, termSlot: termSlot, translationSlot: translationSlot)
        }
        let now = elapsed(at: time)
        let seconds = max(0, now - lastMatchElapsed)
        let points = Self.points(secondsSincePrevious: seconds,
                                 window: Self.window(matches: matches, startLevel: config.startLevel))
        score += points
        matches += 1
        totalPairSeconds += seconds
        lastMatchElapsed = now
        if pool.isTarget(term.wordID), !correctIDs.contains(term.wordID) { correctIDs.append(term.wordID) }
        if let limit = config.answerLimit, matches >= limit {
            finish(at: time)
        } else {
            refill(termSlot: termSlot, translationSlot: translationSlot, matched: term.word, at: time)
        }
        return .match(points: points, termSlot: termSlot, translationSlot: translationSlot)
    }

    /// A new word fills the freed slots, then each tile swaps to a random slot of its column, never one row
    /// for the pair. A word that is not on the board and shares no meaning with it (nor with the
    /// pair just matched, when possible); matched words come back once the deck cycles.
    private mutating func refill(termSlot: Int, translationSlot: Int, matched: GameWord, at time: TimeInterval) {
        let others = terms.enumerated().filter { $0.offset != termSlot }.map(\.element.word)
        guard let word = deck.next(conflictingWith: others + [matched]) ?? deck.next(conflictingWith: others) else {
            finish(at: time)
            return
        }
        terms[termSlot] = Tile(word: word, side: .term)
        translations[translationSlot] = Tile(word: word, side: .translation)
        guard let row = terms.indices.randomElement(using: &placement),
              let other = translations.indices.filter({ $0 != row }).randomElement(using: &placement) else { return }
        terms.swapAt(termSlot, row)
        translations.swapAt(translationSlot, other)
    }

    private mutating func endIfTimeUp(at time: TimeInterval) -> Bool {
        guard let seconds = config.roundSeconds, elapsed(at: time) >= seconds else { return false }
        finish(at: time)
        return true
    }

    private mutating func finish(at time: TimeInterval) {
        pause(at: time)
        if let seconds = config.roundSeconds { elapsedBefore = min(elapsedBefore, seconds) }
        selectedTerm = nil
        selectedTranslation = nil
        isFinished = true
    }

    func result(at time: TimeInterval? = nil) -> GameResult {
        GameResult(kind: .timedPairs, score: score,
                   stats: .timedPairs(matches: matches, mistakes: mistakes, averagePairSeconds: averagePairSeconds),
                   correctWordIDs: correctIDs, missedWordIDs: missedIDs,
                   elapsed: time.map { elapsed(at: $0) } ?? elapsedBefore)
    }
}
