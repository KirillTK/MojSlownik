import Foundation

/// Monotonic seconds for the word games. Every game timer reads one injected clock, so unit tests and
/// UI tests stay deterministic.
protocol GameClock: AnyObject {
    func now() -> TimeInterval
}

final class SystemGameClock: GameClock {
    init() {}

    func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }
}

/// Always 0: the clock of `UITEST_GAMES=quick` and previews. Rounds on it never time out.
final class FrozenGameClock: GameClock {
    init() {}

    func now() -> TimeInterval { 0 }
}

/// A clock that only moves when told to (unit tests, previews).
final class ManualGameClock: GameClock {
    private var time: TimeInterval

    init(start: TimeInterval = 0) {
        time = start
    }

    func now() -> TimeInterval { time }

    func advance(by seconds: TimeInterval) {
        time += seconds
    }

    func set(_ seconds: TimeInterval) {
        time = seconds
    }
}
