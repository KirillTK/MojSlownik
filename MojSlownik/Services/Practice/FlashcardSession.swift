import Foundation

/// What a flashcard session draws from.
enum FlashcardSession: Equatable {
    /// Today's due words (or ten random words when nothing is due).
    case review
    /// Today's plan in the guided session: like `.review`, but reviews are capped by the daily load.
    case today
    /// Only the scope's hard words (forgotten many times, not yet learned).
    case hardWords
    /// Today's plan, then further never-reviewed words (a goal-sized batch).
    case keepGoing
    /// One catalog set: its intro cards, then its due words.
    case set(CatalogSetKey)

    /// The set a replacement intro ("I already know this") comes from; nil = the whole catalog.
    var replacementSet: CatalogSetKey? {
        if case .set(let key) = self { return key }
        return nil
    }
}
