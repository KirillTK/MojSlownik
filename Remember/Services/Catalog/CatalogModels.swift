import Foundation

/// CEFR-style level of a catalog entry. It orders the planner (A1 before A2); sets ignore it for now.
enum CatalogLevel: String, CaseIterable, Comparable, Sendable {
    case a1 = "A1", a2 = "A2"

    /// Lowercase key used in set keys and folder ids ("a1").
    var key: String { rawValue.lowercased() }

    init?(key: String) {
        guard let match = Self.allCases.first(where: { $0.key == key }) else { return nil }
        self = match
    }

    static func < (lhs: CatalogLevel, rhs: CatalogLevel) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }
}

/// Part of speech of a concept; the raw values are the catalog file values.
enum PartOfSpeech: String, CaseIterable, Sendable {
    case noun, verb, adjective, adverb, pronoun, numeral, preposition, conjunction, phrase, other

    /// Localized name for the intro card.
    var title: String {
        switch self {
        case .noun: String(localized: "noun", comment: "Part of speech")
        case .verb: String(localized: "verb", comment: "Part of speech")
        case .adjective: String(localized: "adjective", comment: "Part of speech")
        case .adverb: String(localized: "adverb", comment: "Part of speech")
        case .pronoun: String(localized: "pronoun", comment: "Part of speech")
        case .numeral: String(localized: "numeral", comment: "Part of speech")
        case .preposition: String(localized: "preposition", comment: "Part of speech")
        case .conjunction: String(localized: "conjunction", comment: "Part of speech")
        case .phrase: String(localized: "phrase", comment: "Part of speech")
        case .other: String(localized: "other", comment: "Part of speech")
        }
    }
}

/// `<level>.<topic>`, the key of an auto "Sets" folder ("a1.food").
struct CatalogSetKey: Hashable, Sendable {
    let level: CatalogLevel
    let topic: WordCategory

    init(level: CatalogLevel, topic: WordCategory) {
        self.level = level
        self.topic = topic
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, let level = CatalogLevel(key: parts[0]),
              let topic = WordCategory(stableID: parts[1]) else { return nil }
        self.init(level: level, topic: topic)
    }

    /// The topic's set. Sets are one per topic for now: entries of every level share it, keyed
    /// `a1.<topic>` so stored set folders keep their ids. Split by level once level selection exists.
    init(topic: WordCategory) {
        self.init(level: .a1, topic: topic)
    }

    var rawValue: String { "\(level.key).\(topic.stableID)" }

    /// The topic title only ("Food & drinks"). The level stays in the data but is not shown in the UI
    /// until level selection exists.
    var displayName: String { topic.title }

    /// Sets sort by level, then in `WordCategory.allCases` order.
    static func isOrderedBefore(_ lhs: CatalogSetKey, _ rhs: CatalogSetKey) -> Bool {
        if lhs.level != rhs.level { return lhs.level < rhs.level }
        return (WordCategory.allCases.firstIndex(of: lhs.topic) ?? 0)
            < (WordCategory.allCases.firstIndex(of: rhs.topic) ?? 0)
    }
}

/// One joined catalog entry: a concept with the studied-language term and the translation gloss.
struct CatalogEntry: Identifiable, Equatable, Sendable {
    let id: String
    let level: CatalogLevel
    let topic: WordCategory
    let partOfSpeech: PartOfSpeech
    let rank: Int
    let term: String
    let example: String?
    let gloss: String
    let exampleTranslation: String?

    var set: CatalogSetKey { CatalogSetKey(topic: topic) }
}

/// The entries of one language pair, joined by concept id.
struct PairCatalog: Equatable, Sendable {
    let termCode: String
    let translationCode: String
    /// Sorted by level, rank, id.
    let entries: [CatalogEntry]

    func entries(topic: WordCategory) -> [CatalogEntry] {
        entries.filter { $0.topic == topic }
    }

    /// Topics with at least one entry, excluding `.other`, in `WordCategory.allCases` order.
    var topics: [WordCategory] {
        let present = Set(entries.map(\.topic))
        return WordCategory.allCases.filter { $0 != .other && present.contains($0) }
    }
}

/// Deterministic folder ids: two devices that create the same set offline converge on one row.
enum CatalogFolderID {
    static let namespace = UUID(uuidString: "7C3D6B1E-5A92-4E0B-9B58-2F4C1D8A6E37")!

    static func make(workspaceID: UUID, set: CatalogSetKey) -> UUID {
        make(workspaceID: workspaceID, setRawValue: set.rawValue)
    }

    static func make(workspaceID: UUID, setRawValue: String) -> UUID {
        UUID.v5(namespace: namespace, name: "\(workspaceID.uuidString.lowercased())/\(setRawValue)")
    }
}

extension WordCategory {
    /// SF Symbol of the topic (outline, monochrome).
    var catalogSymbol: String {
        switch self {
        case .basics: "textformat.abc"
        case .time: "clock"
        case .food: "fork.knife"
        case .home: "house"
        case .travel: "airplane"
        case .nature: "leaf"
        case .people: "person.2"
        case .shopping: "bag"
        case .leisure: "figure.run"
        case .work: "briefcase"
        case .health: "cross.case"
        case .other: "square.grid.2x2"
        }
    }
}
