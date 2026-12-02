import Foundation

enum GameStats: Equatable {
    case trueFalse(answers: Int, correct: Int, bestStreak: Int, maxMultiplier: Int)
    case timedPairs(matches: Int, mistakes: Int, averagePairSeconds: Double)
    case memory(moves: Int, pairs: Int)

    /// Answers given (True/false answers, Timed pairs matches and mistakes, Memory moves).
    var answerCount: Int {
        switch self {
        case .trueFalse(let answers, _, _, _): answers
        case .timedPairs(let matches, let mistakes, _): matches + mistakes
        case .memory(let moves, _): moves
        }
    }

    /// Whole percent, 0 when there is nothing to divide by: correct/answers, matches/(matches+mistakes),
    /// pairs/moves.
    var accuracyPercent: Int {
        func percent(_ part: Int, _ whole: Int) -> Int {
            whole > 0 ? Int((Double(part) / Double(whole) * 100).rounded()) : 0
        }
        return switch self {
        case .trueFalse(let answers, let correct, _, _): percent(correct, answers)
        case .timedPairs(let matches, let mistakes, _): percent(matches, matches + mistakes)
        case .memory(let moves, let pairs): percent(pairs, moves)
        }
    }
}

struct GameResult: Equatable {
    let kind: GameKind
    let score: Int
    let stats: GameStats
    /// Unique target word ids answered or matched correctly at least once.
    let correctWordIDs: [UUID]
    /// Unique target word ids with a wrong answer, a timeout or a mismatch, in order of first miss.
    let missedWordIDs: [UUID]
    let elapsed: TimeInterval

    /// The per-round net knowledge step per word, in quarters: -1 for a missed word (wrong or timeout wins),
    /// +1 for a correct word that was not missed (however many times). Memory changes nothing.
    var knowledgeSteps: [UUID: Int] {
        guard kind != .memory else { return [:] }
        var steps: [UUID: Int] = [:]
        for id in correctWordIDs { steps[id] = 1 }
        for id in missedWordIDs { steps[id] = -1 }
        return steps
    }

    /// False when there is no previous best (the first result) and for 0 in a higher-is-better game.
    static func isBetter(_ score: Int, than best: Int?, order: ScoreOrder) -> Bool {
        guard let best else { return false }
        switch order {
        case .higherIsBetter: return score > 0 && score > best
        case .lowerIsBetter: return score < best
        }
    }
}

/// A round closed before its end: records nothing, only logs.
struct GameAbandon: Equatable {
    let kind: GameKind
    let answers: Int
    let elapsed: TimeInterval
}
