import Foundation

enum GameRules {
    static let minimumWords = 6
    static let timedPairsBoardSize = 5
    static let defaultMemoryPairs = 6
    static let roundSeconds: TimeInterval = 60
}

enum GameOrder: Equatable {
    /// Pool order, no shuffling (UI tests, deterministic tests).
    case stable
    case shuffled(seed: UInt64)

    var seed: UInt64? {
        if case .shuffled(let seed) = self { seed } else { nil }
    }
}

struct GameConfig: Equatable {
    /// nil = no timer (Memory).
    var roundSeconds: TimeInterval?
    /// Ends the round after this many answers (True/false) or matches (Timed pairs); nil = no limit.
    var answerLimit: Int?
    var memoryPairs: Int = GameRules.defaultMemoryPairs
    /// Starting difficulty step (for future workouts).
    var startLevel: Int = 0
    var order: GameOrder = .stable
    /// False while VoiceOver runs: a True/false card never expires.
    var answerWindowEnabled: Bool = true
}

/// How a host builds clocks, config overrides and seeds. `.live` is the app; UI tests swap it.
struct GameRoundEnvironment {
    let makeClock: () -> any GameClock
    let overrides: (GameKind, inout GameConfig) -> Void
    let seed: () -> UInt64

    static let live = GameRoundEnvironment(makeClock: { SystemGameClock() }, overrides: { _, _ in },
                                           seed: { UInt64.random(in: UInt64.min...UInt64.max) })
}
