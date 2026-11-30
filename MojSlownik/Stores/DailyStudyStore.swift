import Foundation
import Observation
import SwiftData

/// Local daily activity, separate from vocabulary and the spaced-repetition schedule.
@MainActor
@Observable
final class DailyStudyStore {
    struct Summary: Equatable {
        let completed: Int
        let remaining: Int

        var total: Int { completed + remaining }
        var fraction: Double { total == 0 ? 0 : Double(completed) / Double(total) }
        /// The plan was worked through today: something was completed and nothing is left.
        var isDone: Bool { remaining == 0 && completed > 0 }
    }

    /// Today's plan set split into reviews and new words. It adds up to `Summary.total`.
    struct PlanSplit: Equatable {
        let reviews: Int
        let newWords: Int

        var total: Int { reviews + newWords }
    }

    struct AnswerTotals: Equatable {
        let correct: Int
        let incorrect: Int

        var total: Int { correct + incorrect }
    }

    private let repository: any DailyActivityRepository
    private let calendar: Calendar
    private let logger: any AppLogging
    private var activity: DailyActivity
    private let changeSignal: LocalChangeSignal?

    convenience init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent,
                     now: Date = .now) {
        self.init(repository: UserDefaultsDailyActivityRepository(defaults: defaults),
                  calendar: calendar, now: now)
    }

    init(repository: any DailyActivityRepository, calendar: Calendar = .autoupdatingCurrent, now: Date = .now,
         logger: (any AppLogging)? = nil, changeSignal: LocalChangeSignal? = nil) {
        let logger = logger ?? NoopAppLogger()
        self.changeSignal = changeSignal
        self.logger = logger
        self.repository = LoggingDailyActivityRepository(repository, logger: logger)
        self.calendar = calendar
        if let stored = repository.load(), calendar.isDate(stored.day, inSameDayAs: now) {
            activity = stored
        } else {
            activity = DailyActivity(day: now)
        }
    }

    func refresh(now: Date = .now) {
        guard !calendar.isDate(activity.day, inSameDayAs: now) else { return }
        activity = DailyActivity(day: now)
        repository.clear()
    }

    /// Today's practice. A word answered correctly today (a flashcard Hard/Good/Easy or a correct
    /// quiz/listening answer) stays completed for the rest of the local day, even if FSRS makes it
    /// due again sooner, so the bar never goes backwards. An "Again" (forgot) or wrong answer keeps the
    /// word pending (remaining). A correct quiz answer on a due word also schedules like Good; on a
    /// not-due word the schedule is left alone.
    ///
    /// `catalogNewWords` are catalog entries still to be introduced: each is one more remaining new word.
    func progress(for words: [Word], plannedNewWords: Int? = nil, quota: DailyPlan.NewWordQuota? = nil,
                  catalogNewWords: Int = 0, now: Date = .now) -> Summary {
        let words = words.filter(\.isActive)
        let remaining = reviewWords(for: words, plannedNewWords: plannedNewWords, quota: quota, now: now).count
            + max(0, catalogNewWords)
        return Summary(completed: completedWords(in: words, now: now).count, remaining: remaining)
    }

    /// The same set as `progress(...)` (completed today plus remaining) split into reviews and new words.
    /// "New" means introduced today (`DailyActivity.introducedIDs`) or still never reviewed
    /// (`DailyPlan.isNew`), so a new word that got "Again" stays new for the rest of the day.
    /// Every other word counts as a review, and `reviews + newWords == progress(...).total`.
    /// `catalogNewWords` count as new words of the plan.
    func planSplit(for words: [Word], plannedNewWords: Int? = nil, quota: DailyPlan.NewWordQuota? = nil,
                   catalogNewWords: Int = 0, now: Date = .now) -> PlanSplit {
        let words = words.filter(\.isActive)
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        // Array.contains on purpose: persistent IDs are not hashed here (see docs/architecture.md).
        let introducedIDs = isToday ? (activity.introducedIDs ?? []) : []
        let remaining = reviewWords(for: words, plannedNewWords: plannedNewWords, quota: quota, now: now)
        let planSet = completedWords(in: words, now: now) + remaining
        let newCount = planSet.filter { introducedIDs.contains($0.persistentModelID) || DailyPlan.isNew($0) }.count
        return PlanSplit(reviews: planSet.count - newCount, newWords: newCount + max(0, catalogNewWords))
    }

    /// Words answered correctly today and not pending again. Shared by `progress` and `planSplit`.
    private func completedWords(in words: [Word], now: Date) -> [Word] {
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let completedIDs = isToday ? activity.completedIDs : []
        let pendingIDs = isToday ? activity.pendingIDs : []
        return words.filter {
            completedIDs.contains($0.persistentModelID) && !pendingIDs.contains($0.persistentModelID)
        }
    }

    /// Pending words (kept visible during their ten-minute FSRS (re)learning step) plus due words
    /// not already answered correctly today. With a plan (`plannedNewWords` non-nil) the never-reviewed
    /// words are limited to the planned count, oldest first; every other word is kept as is. With a
    /// `quota` the never-reviewed words are limited per side instead: the oldest own words up to
    /// `quota.own`, then the oldest catalog words (with a `catalogEntryID`) up to `quota.catalog`.
    /// With a plan and a `reviewLimit` the reviews (`rest`) are capped: pending first, then the most
    /// overdue (the guided Today session).
    func reviewWords(for words: [Word], plannedNewWords: Int? = nil, quota: DailyPlan.NewWordQuota? = nil,
                     reviewLimit: Int? = nil, now: Date = .now) -> [Word] {
        let words = words.filter(\.isActive)
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let pendingIDs = isToday ? activity.pendingIDs : []
        let doneIDs = isToday ? Set(activity.completedIDs).union(activity.quizCompletedIDs ?? []) : []
        let current = words.filter {
            pendingIDs.contains($0.persistentModelID)
                || ($0.dueDate <= now && !doneIDs.contains($0.persistentModelID))
        }
        guard let plannedNewWords else {
            guard let reviewLimit else { return current }
            return DailyPlan.reviewBatch(current, pendingIDs: pendingIDs, limit: reviewLimit)
        }
        let isPlannedNew: (Word) -> Bool = { DailyPlan.isNew($0) && !pendingIDs.contains($0.persistentModelID) }
        var rest = current.filter { !isPlannedNew($0) }
        if let reviewLimit {
            rest = DailyPlan.reviewBatch(rest, pendingIDs: pendingIDs, limit: reviewLimit)
        }
        let planned = current.filter(isPlannedNew)
        guard let quota else {
            return rest + DailyPlan.oldestFirst(planned).prefix(max(0, plannedNewWords))
        }
        let own = DailyPlan.oldestFirst(planned.filter { $0.catalogEntryID == nil }).prefix(max(0, quota.own))
        let catalogWords = DailyPlan.oldestFirst(planned.filter { $0.catalogEntryID != nil })
            .prefix(max(0, quota.catalog))
        return rest + own + catalogWords
    }

    /// Never-reviewed words that take a planned new-word slot today: due, not answered today and not
    /// pending (the set `reviewWords` limits), split into own words and catalog words.
    private func plannedNewCandidates(in words: [Word], now: Date) -> (own: [Word], catalog: [Word]) {
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let pendingIDs = isToday ? activity.pendingIDs : []
        let doneIDs = isToday ? Set(activity.completedIDs).union(activity.quizCompletedIDs ?? []) : []
        let candidates = words.filter(\.isActive).filter {
            DailyPlan.isNew($0) && !pendingIDs.contains($0.persistentModelID)
                && $0.dueDate <= now && !doneIDs.contains($0.persistentModelID)
        }
        return (candidates.filter { $0.catalogEntryID == nil }, candidates.filter { $0.catalogEntryID != nil })
    }

    /// Today's 50/50 share of the planned new words between own never-reviewed words and catalog
    /// words and entries. nil without a plan or a goal. `availableCatalogEntries` are entries that
    /// could still be introduced (not yet words). The catalog target counts the catalog words
    /// introduced today (per-day accounting, see `DailyPlan.splitNewWords`).
    func newWordQuota(goalMinutes: Int?, words workspaceWords: [Word], plannedNewWords: Int?,
                      availableCatalogEntries: Int, now: Date = .now) -> DailyPlan.NewWordQuota? {
        guard let plannedNewWords, let goal = DailyPlan.newWordGoal(minutes: goalMinutes) else { return nil }
        let words = workspaceWords.filter(\.isActive)
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let introducedIDs = isToday ? (activity.introducedIDs ?? []) : []
        let introducedCatalog = words.filter {
            $0.catalogEntryID != nil && introducedIDs.contains($0.persistentModelID)
        }.count
        let candidates = plannedNewCandidates(in: words, now: now)
        return DailyPlan.splitNewWords(planned: plannedNewWords, goal: goal, introducedCatalog: introducedCatalog,
                                       catalogAvailable: candidates.catalog.count + max(0, availableCatalogEntries),
                                       ownAvailable: candidates.own.count)
    }

    /// Today's planned new-word count for the workspace's words, nil without a plan. Reads the whole
    /// workspace (not a folder). The review load counts reviews due before the end of the local day plus
    /// reviews answered while due today, so it does not move as the day goes on.
    func plannedNewWordCount(goalMinutes: Int?, words workspaceWords: [Word], now: Date = .now) -> Int? {
        guard let goal = DailyPlan.newWordGoal(minutes: goalMinutes) else { return nil }
        let words = workspaceWords.filter(\.isActive)
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let introducedIDs = isToday ? (activity.introducedIDs ?? []) : []
        let dueTodayAnsweredIDs = isToday ? (activity.dueTodayAnsweredIDs ?? []) : []
        let answeredToday = isToday ? activity.completedIDs + activity.pendingIDs : []
        let introduced = words.filter { introducedIDs.contains($0.persistentModelID) }.count
        let endOfDay = endOfLocalDay(now)
        let reviewLoad = words.filter { word in
            let id = word.persistentModelID
            guard !introducedIDs.contains(id) else { return false }
            if dueTodayAnsweredIDs.contains(id) { return true }
            return !DailyPlan.isNew(word) && word.dueDate < endOfDay && !answeredToday.contains(id)
        }.count
        return DailyPlan.plannedNewWords(goal: goal, introducedToday: introduced, reviewLoad: reviewLoad)
    }

    /// The plan, then further never-reviewed words in scope (a goal-sized batch), oldest first.
    func keepGoingWords(for words: [Word], plannedNewWords: Int?, goalMinutes: Int?,
                        now: Date = .now) -> [Word] {
        let plan = reviewWords(for: words, plannedNewWords: plannedNewWords, now: now)
        let limit = DailyPlan.newWordGoal(minutes: goalMinutes) ?? DailyPlan.defaultMinutes
        return plan + extraNewWords(for: words, excluding: plan, now: now).prefix(limit)
    }

    /// How many catalog entries fill today's plan: the catalog quota minus the never-reviewed catalog
    /// words that already take one of its slots. 0 without a quota (no plan, folder scope).
    func catalogSlots(for words: [Word], quota: DailyPlan.NewWordQuota?, now: Date = .now) -> Int {
        guard let quota else { return 0 }
        let taken = plannedNewCandidates(in: words, now: now).catalog.count
        return max(0, quota.catalog - min(quota.catalog, taken))
    }

    /// "Keep going": the plan plus a goal-sized batch of further never-reviewed words, shared 50/50
    /// with catalog entries by the same short-side rule (`planned = goal = batch size`). `catalogEntries`
    /// is how many entries to introduce on top of the plan's own intros.
    struct KeepGoingBatch: Equatable {
        let words: [Word]
        let catalogEntries: Int
    }

    func keepGoingBatch(for words: [Word], plannedNewWords: Int?, quota: DailyPlan.NewWordQuota?,
                        goalMinutes: Int?, availableExtraCatalogEntries: Int, now: Date = .now) -> KeepGoingBatch {
        guard let quota else {
            return KeepGoingBatch(words: keepGoingWords(for: words, plannedNewWords: plannedNewWords,
                                                        goalMinutes: goalMinutes, now: now),
                                  catalogEntries: 0)
        }
        let plan = reviewWords(for: words, plannedNewWords: plannedNewWords, quota: quota, now: now)
        let limit = DailyPlan.newWordGoal(minutes: goalMinutes) ?? DailyPlan.defaultMinutes
        let extra = extraNewWords(for: words, excluding: plan, now: now)
        let extraOwn = extra.filter { $0.catalogEntryID == nil }
        let extraCatalog = extra.filter { $0.catalogEntryID != nil }
        let split = DailyPlan.splitNewWords(planned: limit, goal: limit, introducedCatalog: 0,
                                            catalogAvailable: extraCatalog.count + max(0, availableExtraCatalogEntries),
                                            ownAvailable: extraOwn.count)
        return KeepGoingBatch(words: plan + extraOwn.prefix(split.own) + extraCatalog.prefix(split.catalog),
                              catalogEntries: max(0, split.catalog - min(split.catalog, extraCatalog.count)))
    }

    /// "Keep going" is offered when the plan is worked through (nothing remaining, catalog entries
    /// included) and either extra never-reviewed words or further catalog entries exist.
    func offersKeepGoing(for words: [Word], plannedNewWords: Int?, quota: DailyPlan.NewWordQuota? = nil,
                         catalogNewWords: Int = 0, catalogHasMoreBeyondPlan: Bool, now: Date = .now) -> Bool {
        guard plannedNewWords != nil,
              progress(for: words, plannedNewWords: plannedNewWords, quota: quota,
                       catalogNewWords: catalogNewWords, now: now).remaining == 0 else { return false }
        return catalogHasMoreBeyondPlan
            || hasExtraNewWords(for: words, plannedNewWords: plannedNewWords, quota: quota, now: now)
    }

    func hasExtraNewWords(for words: [Word], plannedNewWords: Int?, quota: DailyPlan.NewWordQuota? = nil,
                          now: Date = .now) -> Bool {
        let plan = reviewWords(for: words, plannedNewWords: plannedNewWords, quota: quota, now: now)
        return !extraNewWords(for: words, excluding: plan, now: now).isEmpty
    }

    // MARK: Today's plan and sessions

    /// Today's plan for the whole workspace: planned new words, the 50/50 quota and the catalog intros.
    struct TodayPlan: Equatable {
        let planned: Int?
        let quota: DailyPlan.NewWordQuota?
        let intros: [CatalogEntry]
        let catalogHasMoreBeyondPlan: Bool

        var catalogCount: Int { intros.count }
    }

    /// One computation for the hero and the session, so the count and the queue cannot disagree.
    /// `catalogEntries` returns the next available entries for a limit (the closure is asked for
    /// `planned + 1`, one more than the plan can use, to learn whether more exist). Without
    /// `includesCatalog` (a folder is selected, or no catalog) there is no quota and no intro.
    func todayPlan(goalMinutes: Int?, workspaceWords: [Word], includesCatalog: Bool,
                   catalogEntries: (_ limit: Int) -> [CatalogEntry], now: Date = .now) -> TodayPlan {
        let planned = plannedNewWordCount(goalMinutes: goalMinutes, words: workspaceWords, now: now)
        guard includesCatalog else {
            return TodayPlan(planned: planned, quota: nil, intros: [], catalogHasMoreBeyondPlan: false)
        }
        let candidates = catalogEntries((planned ?? 0) + 1)
        let quota = newWordQuota(goalMinutes: goalMinutes, words: workspaceWords, plannedNewWords: planned,
                                 availableCatalogEntries: candidates.count, now: now)
        let slots = catalogSlots(for: workspaceWords, quota: quota, now: now)
        return TodayPlan(planned: planned, quota: quota, intros: Array(candidates.prefix(slots)),
                         catalogHasMoreBeyondPlan: candidates.count > slots)
    }

    /// What a flashcard session starts with, unshuffled (the view shuffles and builds the queue).
    struct SessionPlan: Equatable {
        let words: [Word]
        let intros: [CatalogEntry]
        let order: FlashcardQueue.Order
        /// Nothing is due: the view practices up to ten random words of `words`.
        let isFreePractice: Bool
    }

    func sessionPlan(_ session: FlashcardSession, workspaceWords: [Word], scopeWords: [Word],
                     includesCatalog: Bool, goalMinutes: Int?,
                     catalogEntries: (_ set: CatalogSetKey?, _ limit: Int) -> [CatalogEntry],
                     setWords: (CatalogSetKey) -> [Word], now: Date = .now) -> SessionPlan {
        switch session {
        case .hardWords:
            return SessionPlan(words: StudyProgress.hardWords(scopeWords), intros: [], order: .interleaved,
                               isFreePractice: false)
        case .set(let key):
            let limit = DailyPlan.newWordGoal(minutes: goalMinutes) ?? DailyPlan.defaultMinutes
            return SessionPlan(words: reviewWords(for: setWords(key), plannedNewWords: nil, now: now),
                               intros: catalogEntries(key, limit), order: .introsFirst, isFreePractice: false)
        case .review, .today, .keepGoing:
            let plan = todayPlan(goalMinutes: goalMinutes, workspaceWords: workspaceWords,
                                 includesCatalog: includesCatalog, catalogEntries: { catalogEntries(nil, $0) },
                                 now: now)
            var words: [Word]
            var intros = plan.intros
            if session == .keepGoing {
                let limit = DailyPlan.newWordGoal(minutes: goalMinutes) ?? DailyPlan.defaultMinutes
                let fetched = includesCatalog ? catalogEntries(nil, plan.intros.count + limit) : []
                let batch = keepGoingBatch(for: scopeWords, plannedNewWords: plan.planned, quota: plan.quota,
                                           goalMinutes: goalMinutes,
                                           availableExtraCatalogEntries: max(0, fetched.count - plan.intros.count),
                                           now: now)
                words = batch.words
                intros = Array(fetched.prefix(plan.intros.count + batch.catalogEntries))
            } else {
                let reviewLimit = session == .today ? DailyPlan.sessionReviewLimit(goalMinutes: goalMinutes) : nil
                words = reviewWords(for: scopeWords, plannedNewWords: plan.planned, quota: plan.quota,
                                    reviewLimit: reviewLimit, now: now)
            }
            let free = words.isEmpty && intros.isEmpty && !scopeWords.isEmpty
            return SessionPlan(words: free ? scopeWords : words, intros: intros, order: .interleaved,
                               isFreePractice: free)
        }
    }

    /// The Set screen's primary action. "Due in the set" is what the `.set` session serves.
    func setAction(setWords: [Word], availableEntries: Int, now: Date = .now) -> CatalogSetAction {
        CatalogSetProgress.action(availableEntries: availableEntries,
                                  dueWords: reviewWords(for: setWords, plannedNewWords: nil, now: now).count)
    }

    private func extraNewWords(for words: [Word], excluding plan: [Word], now: Date) -> [Word] {
        let isToday = calendar.isDate(activity.day, inSameDayAs: now)
        let pendingIDs = isToday ? activity.pendingIDs : []
        let included = Set(plan.map(\.persistentModelID))
        return DailyPlan.oldestFirst(words.filter(\.isActive).filter {
            DailyPlan.isNew($0) && !included.contains($0.persistentModelID)
                && !pendingIDs.contains($0.persistentModelID)
        })
    }

    private func endOfLocalDay(_ now: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
    }

    func answerTotals(for words: [Word], now: Date = .now) -> AnswerTotals {
        let words = words.filter(\.isActive)
        guard calendar.isDate(activity.day, inSameDayAs: now) else {
            return AnswerTotals(correct: 0, incorrect: 0)
        }
        let existingIDs = words.map(\.persistentModelID)
        let answers = (activity.answers ?? []).filter { existingIDs.contains($0.wordID) }
        let correct = answers.filter(\.isCorrect).count
        return AnswerTotals(correct: correct, incorrect: answers.count - correct)
    }

    @discardableResult
    func recordPracticeAnswer(word: Word, answer: KnowledgeAnswer, context: ModelContext,
                              mode: PracticeMode, affectsPlan: Bool = true,
                              now: Date = .now) throws -> KnowledgeProgressService.Assessment {
        if !affectsPlan {
            return try recordAnswerOnly(word: word, answer: answer, context: context, mode: mode, now: now)
        }
        // Quiz and listening count toward quiz completion; derived so the two cannot disagree.
        let isQuiz = mode != .flashcards
        let isCorrect = KnowledgeProgressService.isCorrect(answer)
        let next = nextActivity(wordID: word.persistentModelID, isCorrect: isCorrect, isQuiz: isQuiz,
                                wasNew: DailyPlan.isNew(word), wasDueToday: word.dueDate < endOfLocalDay(now), now: now)
        let commit = try repository.prepareSave(next)
        let previous = (word.knowledgeTier, word.consecutiveSoftMisses)
        let previousSRS = SRSState(word: word)
        let previousUpdatedAt = word.updatedAt
        let isDue = word.dueDate <= now
        let assessment = KnowledgeProgressService.apply(answer, to: word)
        let entry: ReviewLogEntry?
        if let grade = SRSEngine.practiceGrade(for: answer, isDue: isDue) {
            let transition = SRSEngine.transition(grade, from: previousSRS, now: now)
            transition.after.write(to: word)
            entry = makeLogEntry(for: word, mode: mode, transition: transition, rating: grade,
                                 affectsSchedule: true, now: now)
        } else {
            entry = makeLogEntry(for: word, mode: mode,
                                 transition: SRSEngine.observation(previousSRS, now: now),
                                 rating: SRSEngine.wouldBeGrade(for: answer), affectsSchedule: false, now: now)
        }
        word.updatedAt = now
        if let entry { context.insert(entry) }
        do {
            try logger.logged("word_progress.save") { try context.save() }
        } catch {
            (word.knowledgeTier, word.consecutiveSoftMisses) = previous
            previousSRS.write(to: word)
            word.updatedAt = previousUpdatedAt
            if let entry { discard(entry, in: context) }
            throw error
        }
        activity = next
        commit()
        logAnswer(mode, isCorrect: isCorrect)
        changeSignal?.notify()
        return assessment
    }

    /// Reinforcement (guided session): the answer is logged and counted, nothing else changes. The
    /// word, its schedule and tier, and today's completed/pending/introduced sets stay as they are.
    private func recordAnswerOnly(word: Word, answer: KnowledgeAnswer, context: ModelContext,
                                  mode: PracticeMode, now: Date) throws -> KnowledgeProgressService.Assessment {
        let isCorrect = KnowledgeProgressService.isCorrect(answer)
        let next = answerOnlyActivity(wordID: word.persistentModelID, isCorrect: isCorrect, now: now)
        let commit = try repository.prepareSave(next)
        let state = SRSState(word: word)
        let entry = makeLogEntry(for: word, mode: mode, transition: SRSEngine.observation(state, now: now),
                                 rating: SRSEngine.wouldBeGrade(for: answer), affectsSchedule: false, now: now)
        if let entry { context.insert(entry) }
        do {
            try logger.logged("word_progress.save") { try context.save() }
        } catch {
            if let entry { discard(entry, in: context) }
            throw error
        }
        activity = next
        commit()
        logAnswer(mode, isCorrect: isCorrect)
        changeSignal?.notify()
        var similarity: Double?
        if case .typed(let expected, let submitted) = answer {
            similarity = KnowledgeProgressService.similarity(expected: expected, submitted: submitted)
        }
        return KnowledgeProgressService.Assessment(isCorrect: isCorrect, similarity: similarity,
                                                   tier: KnowledgeProgressService.tier(for: word),
                                                   tierChanged: false)
    }

    /// Today's activity with only one more answer; every other set is copied unchanged.
    private func answerOnlyActivity(wordID: PersistentIdentifier, isCorrect: Bool, now: Date) -> DailyActivity {
        var next = calendar.isDate(activity.day, inSameDayAs: now) ? activity : DailyActivity(day: now)
        var answers = next.answers ?? []
        answers.append(DailyActivityAnswer(wordID: wordID, isCorrect: isCorrect))
        next.answers = answers
        return next
    }

    func record(wordID: PersistentIdentifier, grade: ReviewGrade, now: Date = .now) throws {
        let next = nextActivity(wordID: wordID, isCorrect: grade != .again, isQuiz: false,
                                wasNew: false, wasDueToday: false, now: now)
        let commit = try repository.prepareSave(next)
        activity = next
        commit()
        logAnswer(.flashcards, isCorrect: grade != .again, grade: grade)
    }

    /// Save the schedule before publishing completion. Restore only this word on failure.
    func review(_ grade: ReviewGrade, to word: Word, context: ModelContext, now: Date = .now) throws {
        // Encoding is prepared first so a serialization failure cannot leave a half-recorded review.
        let next = nextActivity(wordID: word.persistentModelID, isCorrect: grade != .again, isQuiz: false,
                                wasNew: DailyPlan.isNew(word), wasDueToday: word.dueDate < endOfLocalDay(now), now: now)
        let commit = try repository.prepareSave(next)
        let previous = SRSState(word: word)
        let previousKnowledge = (word.knowledgeTier, word.consecutiveSoftMisses)
        let previousUpdatedAt = word.updatedAt
        KnowledgeProgressService.setTier(from: grade, on: word)
        let transition = SRSEngine.transition(grade, from: previous, now: now)
        transition.after.write(to: word)
        let entry = makeLogEntry(for: word, mode: .flashcards, transition: transition, rating: grade,
                                 affectsSchedule: true, now: now)
        word.updatedAt = now
        if let entry { context.insert(entry) }
        do {
            try logger.logged("word_progress.save") { try context.save() }
        } catch {
            previous.write(to: word)
            (word.knowledgeTier, word.consecutiveSoftMisses) = previousKnowledge
            word.updatedAt = previousUpdatedAt
            if let entry { discard(entry, in: context) }
            throw error
        }
        activity = next
        commit()
        logAnswer(.flashcards, isCorrect: grade != .again, grade: grade)
        changeSignal?.notify()
    }

    /// Drops an entry whose save failed. Nothing was written to the store; the delete also takes
    /// the pending insert out of the context so a later save cannot persist it. (On iOS 26 the
    /// same context may still return the dropped object from a fetch until it is reloaded; other
    /// contexts, which sync and the views use, never see it.)
    private func discard(_ entry: ReviewLogEntry, in context: ModelContext) {
        context.delete(entry)
        context.processPendingChanges()
    }

    /// The review-log entry saved together with the word; nil for a word without a sync uuid.
    private func makeLogEntry(for word: Word, mode: PracticeMode, transition: ReviewTransition,
                              rating: ReviewGrade, affectsSchedule: Bool, now: Date) -> ReviewLogEntry? {
        guard let wordID = word.uuid else { return nil }
        return ReviewLogEntry(wordID: wordID, workspaceID: word.effectiveWorkspaceID, mode: mode,
                              transition: transition, rating: rating, affectsSchedule: affectsSchedule,
                              reviewedAt: now)
    }

    /// Practice screen and result only (never the word); listening also counts toward quiz completion.
    private func logAnswer(_ mode: PracticeMode, isCorrect: Bool, grade: ReviewGrade? = nil) {
        var properties: [LogKey: LogValue] = [.mode: .name(mode), .correct: .bool(isCorrect)]
        if let grade { properties[.grade] = .name(grade) }
        logger.log(.practiceAnswered, properties)
    }

    private func nextActivity(wordID: PersistentIdentifier, isCorrect: Bool, isQuiz: Bool, wasNew: Bool,
                              wasDueToday: Bool, now: Date) -> DailyActivity {
        var next = calendar.isDate(activity.day, inSameDayAs: now) ? activity : DailyActivity(day: now)
        // A repeat answer to a word first answered today must not become "due today" just because its
        // own reschedule landed before the end of the day.
        let answeredBefore = next.completedIDs.contains(wordID) || next.pendingIDs.contains(wordID)
        var quizCompletedIDs = next.quizCompletedIDs ?? []
        quizCompletedIDs.removeAll { $0 == wordID }
        next.completedIDs.removeAll { $0 == wordID }
        next.pendingIDs.removeAll { $0 == wordID }
        if !isCorrect {
            next.pendingIDs.append(wordID)
        } else {
            next.completedIDs.append(wordID)
            if isQuiz { quizCompletedIDs.append(wordID) }
        }
        next.quizCompletedIDs = quizCompletedIDs
        var answers = next.answers ?? []
        answers.append(DailyActivityAnswer(wordID: wordID, isCorrect: isCorrect))
        next.answers = answers
        var introducedIDs = next.introducedIDs ?? []
        if wasNew, !introducedIDs.contains(wordID) { introducedIDs.append(wordID) }
        var dueTodayAnsweredIDs = next.dueTodayAnsweredIDs ?? []
        if wasDueToday, !answeredBefore, !dueTodayAnsweredIDs.contains(wordID) { dueTodayAnsweredIDs.append(wordID) }
        // Keep the stored JSON as before until the plan fields are needed.
        next.introducedIDs = introducedIDs.isEmpty ? nil : introducedIDs
        next.dueTodayAnsweredIDs = dueTodayAnsweredIDs.isEmpty ? nil : dueTodayAnsweredIDs
        return next
    }
}
