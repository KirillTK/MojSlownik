import Foundation

/// The daily study plan: a daily new-word goal, never a cap. Pure rules; stores supply the counts.
enum DailyPlan {
    static let minuteOptions = [5, 10, 20, 30]
    static let defaultMinutes = 10
    static let typicalMinutes = 10
    /// Review load above this many goals means no new words for the day.
    static let backlogFactor = 3

    enum Tone: Equatable {
        case relaxed, typical, serious, intensive
    }

    static func isAllowed(_ minutes: Int) -> Bool { minuteOptions.contains(minutes) }

    /// New words per day for the chosen minutes (1:1 for now); nil = no plan or an unknown value.
    static func newWordGoal(minutes: Int?) -> Int? {
        guard let minutes, isAllowed(minutes) else { return nil }
        return minutes
    }

    static func isNew(_ word: Word) -> Bool {
        StudyProgress.stage(of: word) == .new
    }

    /// New words in today's plan. nil goal = no plan. A review load above `backlogFactor * goal`
    /// empties the day's new words; otherwise the goal minus what was introduced today.
    static func plannedNewWords(goal: Int?, introducedToday: Int, reviewLoad: Int) -> Int? {
        guard let goal else { return nil }
        if reviewLoad > backlogFactor * goal { return 0 }
        return max(0, goal - introducedToday)
    }

    static func tone(minutes: Int) -> Tone {
        switch minutes {
        case ..<10: .relaxed
        case 10: .typical
        case ..<30: .serious
        default: .intensive
        }
    }

    /// Oldest first by `(createdAt, uuid)`.
    static func oldestFirst(_ words: [Word]) -> [Word] {
        words.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return ($0.uuid?.uuidString ?? "") < ($1.uuid?.uuidString ?? "")
        }
    }
}
