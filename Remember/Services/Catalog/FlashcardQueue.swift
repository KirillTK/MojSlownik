import Foundation
import SwiftData

/// The state machine of a flashcard session: catalog intro cards and the plan's words (interleaved
/// or intros first), with recall cards appended for words the user chose to learn. Pure value type; the view keeps
/// it in `@State`. Words are keyed by `PersistentIdentifier`, never by `uuid` (sync adoption
/// rekeys the uuid, the persistent id stays).
struct FlashcardQueue: Equatable {
    enum Item: Equatable {
        case word(PersistentIdentifier)
        case intro(CatalogEntry)
    }

    /// The card to show: a word that resolved, or an intro.
    enum Resolved {
        case word(Word)
        case intro(CatalogEntry)
    }

    /// The latest "I already know this" and where its replacement intro was queued.
    struct LastKnown: Equatable {
        let entryID: String
        let replacementIndex: Int?
    }

    private(set) var items: [Item]
    private(set) var index = 0
    /// Intros not yet answered; each reserves one recall slot in `total`.
    private(set) var unresolvedIntroIDs: Set<String>
    /// Every intro ever queued, so planner replacements never repeat one.
    private(set) var introEntryIDs: Set<String>
    private(set) var lastKnown: LastKnown?

    /// How intros and words are arranged at the start.
    enum Order {
        /// Intro, word, intro, word... starting with an intro; the rest of the longer list follows.
        case interleaved
        /// Every intro, then every word.
        case introsFirst
    }

    /// The caller shuffles the words; the queue keeps the order it gets.
    init(words: [PersistentIdentifier], intros: [CatalogEntry] = [], order: Order = .interleaved) {
        switch order {
        case .introsFirst:
            items = intros.map(Item.intro) + words.map(Item.word)
        case .interleaved:
            var result: [Item] = []
            for position in 0..<max(intros.count, words.count) {
                if position < intros.count { result.append(.intro(intros[position])) }
                if position < words.count { result.append(.word(words[position])) }
            }
            items = result
        }
        unresolvedIntroIDs = Set(intros.map(\.id))
        introEntryIDs = Set(intros.map(\.id))
    }

    var isEmpty: Bool { items.isEmpty }

    /// Session progress denominator: every item plus the recall slot each open intro reserves.
    var total: Int { items.count + unresolvedIntroIDs.count }

    var currentItem: Item? { items.indices.contains(index) ? items[index] : nil }

    /// Distinct words in the session (the completed screen counts these; intros are not words yet).
    var distinctWordCount: Int {
        Set(items.compactMap { item -> PersistentIdentifier? in
            if case .word(let id) = item { return id }
            return nil
        }).count
    }

    mutating func advance() {
        index += 1
    }

    /// An "Again" grade: the word comes back at the end.
    mutating func appendAgain(_ item: Item) {
        items.append(item)
    }

    /// "Learn": the intro is answered and its recall card goes to the end of the session.
    mutating func learn(modelID: PersistentIdentifier) {
        if case .intro(let entry) = currentItem { unresolvedIntroIDs.remove(entry.id) }
        items.append(.word(modelID))
        advance()
    }

    /// "I already know this": the intro is answered; the planner's next entry (if any) is queued as
    /// a new intro at the end.
    mutating func markKnown(replacement: CatalogEntry?) {
        guard case .intro(let entry) = currentItem else { return }
        unresolvedIntroIDs.remove(entry.id)
        var replacementIndex: Int?
        if let replacement {
            items.append(.intro(replacement))
            unresolvedIntroIDs.insert(replacement.id)
            introEntryIDs.insert(replacement.id)
            replacementIndex = items.count - 1
        }
        lastKnown = LastKnown(entryID: entry.id, replacementIndex: replacementIndex)
        advance()
    }

    /// Undo of a known entry (only with the entry `CatalogUndoController.undo()` returned). The card
    /// is reinserted at the current index, which stays correct with interleaving. The replacement is dropped when the user has not reached it yet, and the card is shown again.
    mutating func undoKnown(_ entry: CatalogEntry) {
        if let last = lastKnown, last.entryID == entry.id, let replacementIndex = last.replacementIndex,
           replacementIndex >= index, items.indices.contains(replacementIndex),
           case .intro(let replacement) = items[replacementIndex] {
            items.remove(at: replacementIndex)
            unresolvedIntroIDs.remove(replacement.id)
            introEntryIDs.remove(replacement.id)
        }
        lastKnown = nil
        // The consumed copy of the card goes, so the session does not count it twice.
        if let consumed = items.firstIndex(of: .intro(entry)), consumed < index {
            items.remove(at: consumed)
            index -= 1
        }
        items.insert(.intro(entry), at: min(index, items.count))
        unresolvedIntroIDs.insert(entry.id)
        introEntryIDs.insert(entry.id)
    }

    /// The first card from the current position that can be shown. A word item the resolver does
    /// not find (deleted meanwhile) is skipped, and so is an intro that is no longer available (another
    /// session met the entry). A pending "already known" entry is not written yet, so it stays
    /// available. nil when the session is over.
    func resolveCurrent(using resolve: (PersistentIdentifier) -> Word?,
                        isIntroAvailable: (CatalogEntry) -> Bool = { _ in true })
        -> (index: Int, card: Resolved)? {
        var position = index
        while items.indices.contains(position) {
            switch items[position] {
            case .intro(let entry):
                if isIntroAvailable(entry) { return (position, .intro(entry)) }
                position += 1
            case .word(let id):
                if let word = resolve(id) { return (position, .word(word)) }
                position += 1
            }
        }
        return nil
    }

    /// Moves `index` past unresolvable items (the view calls it from `onChange`, not from `body`).
    /// A skipped unavailable intro stops reserving a recall slot, so `total` shrinks.
    mutating func skipUnresolved(using resolve: (PersistentIdentifier) -> Word?,
                                 isIntroAvailable: (CatalogEntry) -> Bool = { _ in true }) {
        let target = resolveCurrent(using: resolve, isIntroAvailable: isIntroAvailable)?.index ?? items.count
        for position in index..<max(index, target) {
            if case .intro(let entry) = items[position] { unresolvedIntroIDs.remove(entry.id) }
        }
        index = target
    }
}
