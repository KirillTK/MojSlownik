import Foundation
import SwiftData

/// The daily study plan: the load sets the day's new words, never a cap; sessions are `sessionSize`
/// words. Pure rules; stores supply the counts.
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

    /// Words in one guided Today session (a plan batch or a "Learn more" batch).
    static let sessionSize = 10

    struct BatchCounts: Equatable {
        let reviews: Int
        let own: Int
        let catalog: Int
        var total: Int { reviews + own + catalog }
    }

    /// Reviews first (at most `size`), then the free slots split 50/50 by `splitNewWords`
    /// (planned = goal = free slots, introducedCatalog 0): catalog floor(slots/2), own the odd slot,
    /// a short side gives its slots to the other. Negative inputs count as 0.
    static func batchCounts(size: Int = sessionSize, reviews: Int, own: Int, catalog: Int) -> BatchCounts {
        let size = max(0, size)
        let takenReviews = min(size, max(0, reviews))
        let slots = size - takenReviews
        let quota = splitNewWords(planned: slots, goal: slots, introducedCatalog: 0,
                                  catalogAvailable: catalog, ownAvailable: own)
        return BatchCounts(reviews: takenReviews, own: quota.own, catalog: quota.catalog)
    }

    /// What the next hero tap serves in the selected scope.
    enum BatchKind: Equatable { case plan, extra, none }

    enum HeroAction: Equatable { case start, `continue`, learnMore, freePractice }

    /// none -> freePractice; extra -> learnMore (whatever planDone); planDone -> learnMore;
    /// completedToday == 0 -> start; else continue.
    static func heroAction(planDone: Bool, completedToday: Int, batch: BatchKind) -> HeroAction {
        switch batch {
        case .none: return .freePractice
        case .extra: return .learnMore
        case .plan:
            if planDone { return .learnMore }
            return completedToday == 0 ? .start : .continue
        }
    }

    /// The done screen's "Today" card (pure; Ints only).
    struct DayCard: Equatable {
        enum Result: Equatable { case goalReached, gained(Int), none }
        /// Bar start: before's own fraction, clamped to 0...end (never visibly drops).
        let start: Double
        /// Bar end: after.completed / after.total, clamped to 0...1 (0 when total is 0).
        let end: Double
        let result: Result
    }

    /// done = total > 0 && completed == total. goalReached when after is done and before was not;
    /// else gained(after.completed - before.completed) when > 0; else none.
    static func dayCard(beforeCompleted: Int, beforeTotal: Int, afterCompleted: Int, afterTotal: Int) -> DayCard {
        func fraction(_ completed: Int, _ total: Int) -> Double {
            total > 0 ? min(1, max(0, Double(completed) / Double(total))) : 0
        }
        func isDone(_ completed: Int, _ total: Int) -> Bool { total > 0 && completed == total }
        let end = fraction(afterCompleted, afterTotal)
        let start = min(end, fraction(beforeCompleted, beforeTotal))
        let result: DayCard.Result
        if isDone(afterCompleted, afterTotal), !isDone(beforeCompleted, beforeTotal) {
            result = .goalReached
        } else if afterCompleted - beforeCompleted > 0 {
            result = .gained(afterCompleted - beforeCompleted)
        } else {
            result = .none
        }
        return DayCard(start: start, end: end, result: result)
    }

    /// A capped batch of reviews: pending words first (input order), then the most overdue
    /// (`dueDate` ascending, oldest created first on ties).
    static func reviewBatch(_ reviews: [Word], pendingIDs: [PersistentIdentifier], limit: Int) -> [Word] {
        // Array.contains on purpose: persistent IDs are not hashed here (see docs/architecture.md).
        let pending = reviews.filter { pendingIDs.contains($0.persistentModelID) }
        let others = reviews.filter { !pendingIDs.contains($0.persistentModelID) }.sorted {
            if $0.dueDate != $1.dueDate { return $0.dueDate < $1.dueDate }
            return isOlder($0, than: $1)
        }
        return Array((pending + others).prefix(max(0, limit)))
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
        words.sorted(by: isOlder)
    }

    private static func isOlder(_ lhs: Word, than rhs: Word) -> Bool {
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return (lhs.uuid?.uuidString ?? "") < (rhs.uuid?.uuidString ?? "")
    }
}
