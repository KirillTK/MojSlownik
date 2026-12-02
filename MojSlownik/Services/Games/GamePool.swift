import Foundation

/// Why a game cannot start with this pool.
enum GameSetupError: Error, Equatable {
    case notEnoughWords(have: Int, need: Int)
    /// Enough words, but not enough with pairwise different meanings to fill the board.
    case boardIncomplete
}

struct GameWord: Equatable, Identifiable {
    let id: UUID
    let term: String
    let translation: String
    let createdAt: Date
}

extension GameWord {
    /// nil for an inactive word, a word without a sync uuid, or an empty term or translation.
    init?(_ word: Word) {
        guard word.isActive, let id = word.uuid else { return nil }
        let term = word.term.trimmingCharacters(in: .whitespacesAndNewlines)
        let translation = word.translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, !translation.isEmpty else { return nil }
        self.init(id: id, term: term, translation: translation, createdAt: word.createdAt)
    }
}

/// A text can hold several meanings ("house, home"). Every correctness, distractor and board check
/// compares meaning sets, never whole strings.
enum GameMeaning {
    static func set(_ text: String) -> Set<String> {
        Set(text.split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { Word.normalizedText(String($0)) }
            .filter { !$0.isEmpty })
    }

    static func share(_ lhs: String, _ rhs: String) -> Bool {
        !set(lhs).isDisjoint(with: set(rhs))
    }
}

struct GameMeaningPair: Equatable {
    let term: Set<String>
    let translation: Set<String>
}

/// The words a game works with: `targets` drive prompts, board and card words, misses and correct ids;
/// `filler` only supplies distractors and refills once the targets are used up (never scored).
struct GamePool: Equatable {
    let targets: [GameWord]
    let filler: [GameWord]
    /// Every (term meanings, translation meanings) of every input word, built before dedupe.
    let knownPairs: [GameMeaningPair]

    /// Targets then filler, after dedupe.
    var words: [GameWord] { targets + filler }
    var count: Int { targets.count + filler.count }
    var targetIDs: Set<UUID> { Set(targets.map(\.id)) }

    func isTarget(_ id: UUID) -> Bool { targets.contains { $0.id == id } }

    /// Both lists oldest first (`createdAt`, then id); dedupe on the normalized full term and translation
    /// keeps the oldest, targets first, so a filler word that repeats a target is dropped.
    static func make(targets: [GameWord], filler: [GameWord] = []) -> GamePool {
        let pairs = (targets + filler).map {
            GameMeaningPair(term: GameMeaning.set($0.term), translation: GameMeaning.set($0.translation))
        }
        var seenTerms = Set<String>()
        var seenTranslations = Set<String>()
        func deduped(_ words: [GameWord]) -> [GameWord] {
            oldestFirst(words).filter { word in
                let term = Word.normalizedText(word.term)
                let translation = Word.normalizedText(word.translation)
                guard !seenTerms.contains(term), !seenTranslations.contains(translation) else { return false }
                seenTerms.insert(term)
                seenTranslations.insert(translation)
                return true
            }
        }
        let keptTargets = deduped(targets)
        let keptFiller = deduped(filler)
        return GamePool(targets: keptTargets, filler: keptFiller, knownPairs: pairs)
    }

    /// The workspace game: targets are the whole pool.
    static func workspace(_ words: [Word]) -> GamePool {
        make(targets: words.compactMap(GameWord.init))
    }

    private static func oldestFirst(_ words: [GameWord]) -> [GameWord] {
        words.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    /// True when some known pair's term meanings intersect the term's and its translation meanings
    /// intersect the translation's.
    func isKnownPair(term: String, translation: String) -> Bool {
        let termSet = GameMeaning.set(term)
        let translationSet = GameMeaning.set(translation)
        return knownPairs.contains {
            !$0.term.isDisjoint(with: termSet) && !$0.translation.isDisjoint(with: translationSet)
        }
    }

    /// Greedy pick, in pool order, of up to `count` words whose term meanings and translation meanings are
    /// pairwise disjoint (targets first). Used as the playability measure and as the deterministic fallback
    /// when a shuffled draw cannot fill a board.
    func disjointSelection(count: Int) -> [GameWord] {
        var picked: [GameWord] = []
        for word in words where picked.count < count {
            if !picked.contains(where: { GamePool.conflict($0, word) }) { picked.append(word) }
        }
        return picked
    }

    /// Two words conflict when their term meanings or their translation meanings intersect.
    static func conflict(_ lhs: GameWord, _ rhs: GameWord) -> Bool {
        GameMeaning.share(lhs.term, rhs.term) || GameMeaning.share(lhs.translation, rhs.translation)
    }

    /// Checked on the combined pool by the picker, the Today status, the game screen and `makeRound`.
    func isPlayable(for kind: GameKind, config: GameConfig? = nil) -> Result<Void, GameSetupError> {
        if count < kind.minimumWords { return .failure(.notEnoughWords(have: count, need: kind.minimumWords)) }
        let config = config ?? kind.defaultConfig
        switch kind {
        case .trueFalse:
            let hasDistractor = words.contains { word in
                words.contains { other in
                    other.id != word.id && !GameMeaning.share(word.translation, other.translation)
                        && !isKnownPair(term: word.term, translation: other.translation)
                }
            }
            return hasDistractor ? .success(()) : .failure(.boardIncomplete)
        case .timedPairs:
            let need = GameRules.timedPairsBoardSize + 1
            return disjointSelection(count: need).count >= need ? .success(()) : .failure(.boardIncomplete)
        case .memory:
            let need = max(1, config.memoryPairs)
            return disjointSelection(count: need).count >= need ? .success(()) : .failure(.boardIncomplete)
        }
    }
}

/// What the Today games card shows below the chips (pure; the view maps it to copy).
enum GamesEntryStatus: Equatable {
    case minimum(have: Int)
    case noDistinctWords
    case lastResult(kind: GameKind, score: Int)
    case intro

    static func make(pool: GamePool, lastResult: (kind: GameKind, score: Int)?) -> GamesEntryStatus {
        let results = GameKind.allCases.map { pool.isPlayable(for: $0) }
        if results.allSatisfy({ if case .failure(.notEnoughWords) = $0 { true } else { false } }) {
            return .minimum(have: pool.count)
        }
        if results.allSatisfy({ if case .failure = $0 { true } else { false } }) { return .noDistinctWords }
        if let lastResult { return .lastResult(kind: lastResult.kind, score: lastResult.score) }
        return .intro
    }
}
