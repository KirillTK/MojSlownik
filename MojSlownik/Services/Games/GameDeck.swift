import Foundation

/// Draws words from a pool for a round. A cycle is the targets then the filler (each shuffled with the
/// seed, or in pool order when stable); when it runs out a new cycle starts. Targets are always drawn
/// before filler.
struct GameDeck {
    private let pool: GamePool
    private let order: GameOrder
    private var remaining: [GameWord] = []
    private var cycle = 0
    private var lastID: UUID?

    init(pool: GamePool, order: GameOrder) {
        self.pool = pool
        self.order = order
        startCycle()
    }

    private mutating func startCycle() {
        switch order {
        case .stable:
            remaining = pool.targets + pool.filler
        case .shuffled(let seed):
            var generator = SeededGenerator(seed: seed &+ UInt64(cycle) &* 0x1000_0001)
            remaining = pool.targets.shuffled(using: &generator) + pool.filler.shuffled(using: &generator)
        }
        cycle += 1
    }

    /// The next word that shares no meaning (term or translation) with a `board` word, never the word
    /// returned last unless it is the only candidate. `targetsOnly` skips filler (True/false prompts).
    /// Starts a new cycle when the current one has no candidate; nil only when no word fits at all.
    mutating func next(conflictingWith board: [GameWord] = [], targetsOnly: Bool = false) -> GameWord? {
        let targetIDs = targetsOnly ? pool.targetIDs : []
        func isCandidate(_ word: GameWord) -> Bool {
            (!targetsOnly || targetIDs.contains(word.id)) && !board.contains { GamePool.conflict($0, word) }
        }
        for attempt in 0..<2 {
            let candidates = remaining.indices.filter { isCandidate(remaining[$0]) }
            if let index = candidates.first(where: { remaining[$0].id != lastID }) ?? candidates.first {
                let word = remaining.remove(at: index)
                lastID = word.id
                return word
            }
            if attempt == 0 { startCycle() }
        }
        return nil
    }

    /// A non-consuming lookup (it never moves the prompt cursor). A distractor's translation shares no
    /// meaning with `word`'s and is not a known pair of its term. `.stable` scans the pool after `word`
    /// with wrap-around; shuffled takes a uniform draw from `rng` (a generator separate from the deck's).
    func distractor(for word: GameWord, rng: inout SeededGenerator) -> GameWord? {
        let words = pool.words
        func isCandidate(_ other: GameWord) -> Bool {
            other.id != word.id && !GameMeaning.share(word.translation, other.translation)
                && !pool.isKnownPair(term: word.term, translation: other.translation)
        }
        let start = (words.firstIndex { $0.id == word.id } ?? -1) + 1
        let scan = (0..<words.count).map { words[(start + $0) % max(1, words.count)] }
        let candidates = scan.filter(isCandidate)
        switch order {
        case .stable: return candidates.first
        case .shuffled: return candidates.isEmpty ? nil : candidates[Int.random(in: 0..<candidates.count, using: &rng)]
        }
    }
}
