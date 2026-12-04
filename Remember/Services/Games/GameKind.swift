import Foundation

enum ScoreOrder: Equatable {
    case higherIsBetter, lowerIsBetter
}

/// The single registry of word games: add a case here and the picker, the Today card and the round host
/// pick it up.
enum GameKind: String, CaseIterable, Codable, Identifiable, Hashable {
    case trueFalse = "true_false"
    case timedPairs = "timed_pairs"
    case memory

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .trueFalse: LocalizedStringResource("True or false")
        case .timedPairs: LocalizedStringResource("Timed pairs")
        case .memory: LocalizedStringResource("Memory")
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .trueFalse:
            LocalizedStringResource("Is the translation right? Answer faster and faster, a streak multiplies points")
        case .timedPairs: LocalizedStringResource("Match a word and its translation while the minute runs")
        case .memory: LocalizedStringResource("Turn cards over and find the pairs. No timer")
        }
    }

    var symbol: String {
        switch self {
        case .trueFalse: "arrow.left.arrow.right"
        case .timedPairs: "timer"
        case .memory: "rectangle.grid.3x2"
        }
    }

    var minimumWords: Int { GameRules.minimumWords }

    var scoreOrder: ScoreOrder { self == .memory ? .lowerIsBetter : .higherIsBetter }

    var isTimed: Bool { self != .memory }

    var defaultConfig: GameConfig {
        GameConfig(roundSeconds: isTimed ? GameRules.roundSeconds : nil)
    }

    /// Builds the round after checking `pool.isPlayable`; a typed failure instead of a partial board.
    func makeRound(pool: GamePool, config: GameConfig) -> Result<GameRoundState, GameSetupError> {
        if case .failure(let error) = pool.isPlayable(for: self, config: config) { return .failure(error) }
        let state: GameRoundState
        switch self {
        case .trueFalse: state = .trueFalse(TrueFalseRound(pool: pool, config: config))
        case .timedPairs: state = .timedPairs(TimedPairsRound(pool: pool, config: config))
        case .memory: state = .memory(MemoryRound(pool: pool, config: config))
        }
        return .success(state)
    }
}

/// A running round of any kind, with forwarding accessors for the session.
enum GameRoundState {
    case trueFalse(TrueFalseRound)
    case timedPairs(TimedPairsRound)
    case memory(MemoryRound)

    var isFinished: Bool {
        switch self {
        case .trueFalse(let round): round.isFinished
        case .timedPairs(let round): round.isFinished
        case .memory(let round): round.isFinished
        }
    }

    var score: Int {
        switch self {
        case .trueFalse(let round): round.score
        case .timedPairs(let round): round.score
        case .memory(let round): round.score
        }
    }

    /// Answers so far (True/false answers, Timed pairs matches and mistakes, Memory moves).
    var answerCount: Int {
        switch self {
        case .trueFalse(let round): round.answers
        case .timedPairs(let round): round.answers
        case .memory(let round): round.moves
        }
    }

    mutating func start(at time: TimeInterval) {
        switch self {
        case .trueFalse(var round): round.start(at: time); self = .trueFalse(round)
        case .timedPairs(var round): round.start(at: time); self = .timedPairs(round)
        case .memory: break
        }
    }

    mutating func pause(at time: TimeInterval) {
        switch self {
        case .trueFalse(var round): round.pause(at: time); self = .trueFalse(round)
        case .timedPairs(var round): round.pause(at: time); self = .timedPairs(round)
        case .memory: break
        }
    }

    mutating func resume(at time: TimeInterval) {
        switch self {
        case .trueFalse(var round): round.resume(at: time); self = .trueFalse(round)
        case .timedPairs(var round): round.resume(at: time); self = .timedPairs(round)
        case .memory: break
        }
    }

    func elapsed(at time: TimeInterval) -> TimeInterval {
        switch self {
        case .trueFalse(let round): round.elapsed(at: time)
        case .timedPairs(let round): round.elapsed(at: time)
        case .memory: 0
        }
    }

    func result(kind: GameKind, at time: TimeInterval? = nil) -> GameResult {
        switch self {
        case .trueFalse(let round): round.result(kind: kind, at: time)
        case .timedPairs(let round): round.result(at: time)
        case .memory(let round): round.result()
        }
    }
}
