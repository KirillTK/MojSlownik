import Foundation

/// Memory: flip cards and find word ↔ translation pairs. No timer; the score is the number of moves
/// (a move is a second flip). Marks no word as missed.
struct MemoryRound {
    enum CardState: Equatable { case down, up, matched }

    struct Card: Equatable, Identifiable {
        let id: Int
        let word: GameWord
        let side: GameSide
        var state: CardState = .down

        var wordID: UUID { word.id }
        var text: String { side == .term ? word.term : word.translation }
    }

    enum Outcome: Equatable {
        /// Matched or already face up, finished, or out of range: nothing changed.
        case ignored
        case flipped
        case match
        case mismatch(Int, Int)
    }

    private(set) var cards: [Card] = []
    private(set) var moves = 0
    private(set) var pairsFound = 0
    private let pairCount: Int

    init(pool: GamePool, config: GameConfig) {
        var deck = GameDeck(pool: pool, order: config.order)
        var picked: [GameWord] = []
        let wanted = max(1, config.memoryPairs)
        while picked.count < wanted, let word = deck.next(conflictingWith: picked) { picked.append(word) }
        if picked.count < wanted { picked = pool.disjointSelection(count: wanted) }
        guard picked.count == wanted else {
            pairCount = 0
            return
        }
        pairCount = wanted
        var layout: [(GameWord, GameSide)] = []
        for word in picked {
            layout.append((word, .term))
            layout.append((word, .translation))
        }
        if case .shuffled(let seed) = config.order {
            var generator = SeededGenerator(seed: seed &+ 4)
            layout.shuffle(using: &generator)
        }
        cards = layout.enumerated().map { Card(id: $0.offset, word: $0.element.0, side: $0.element.1) }
    }

    var isFinished: Bool { pairCount == 0 || pairsFound == pairCount }
    var score: Int { moves }
    /// Memory marks no word as missed (OD-5).
    var missedIDs: [UUID] { [] }

    private var openIndices: [Int] { cards.indices.filter { cards[$0].state == .up } }
    var hasOpenMismatch: Bool { openIndices.count == 2 }

    /// Turns an open mismatch back down.
    mutating func hideMismatch() {
        let open = openIndices
        guard open.count == 2 else { return }
        for index in open { cards[index].state = .down }
    }

    @discardableResult
    mutating func flip(_ index: Int) -> Outcome {
        guard !isFinished, cards.indices.contains(index) else { return .ignored }
        hideMismatch()
        guard cards[index].state == .down else { return .ignored }
        cards[index].state = .up
        let open = openIndices
        guard open.count == 2 else { return .flipped }
        moves += 1
        let first = open[0]
        let second = open[1]
        if cards[first].wordID == cards[second].wordID {
            cards[first].state = .matched
            cards[second].state = .matched
            pairsFound += 1
            return .match
        }
        return .mismatch(first, second)
    }

    func result() -> GameResult {
        GameResult(kind: .memory, score: moves, stats: .memory(moves: moves, pairs: pairsFound),
                   correctWordIDs: [], missedWordIDs: [], elapsed: 0)
    }
}
