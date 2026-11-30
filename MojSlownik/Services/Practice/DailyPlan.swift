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

    /// How many of today's planned new words come from each side.
    struct NewWordQuota: Equatable {
        let own: Int
        let catalog: Int

        var total: Int { own + catalog }
        static let zero = NewWordQuota(own: 0, catalog: 0)
    }

    /// Shares the planned new-word slots 50/50 between catalog entries and the user's own
    /// never-reviewed words. The catalog's half is `floor(goal / 2)` (own words get the odd slot).
    /// Per-day accounting: the catalog target is that half minus the catalog words already
    /// introduced today (capped by `planned`), so the day keeps its 50/50 composition while it
    /// is worked through. A side that is short gives its slots to the other one.
    /// `planned <= 0` (backlog rule, goal reached) gives `.zero`.
    static func splitNewWords(planned: Int, goal: Int, introducedCatalog: Int,
                              catalogAvailable: Int, ownAvailable: Int) -> NewWordQuota {
        let planned = max(0, planned)
        guard planned > 0 else { return .zero }
        let catalogAvailable = max(0, catalogAvailable)
        let ownAvailable = max(0, ownAvailable)
        let catalogTarget = min(planned, max(0, max(0, goal) / 2 - max(0, introducedCatalog)))
        let ownTarget = planned - catalogTarget
        let catalogBase = min(catalogTarget, catalogAvailable)
        let ownBase = min(ownTarget, ownAvailable)
        let catalog = catalogBase + min(catalogAvailable - catalogBase, ownTarget - ownBase)
        let own = ownBase + min(ownAvailable - ownBase, catalogTarget - catalogBase)
        return NewWordQuota(own: own, catalog: catalog)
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
