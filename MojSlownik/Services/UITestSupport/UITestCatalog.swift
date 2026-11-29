#if DEBUG
import Foundation

/// The catalog a UI-test launch uses (`UITEST_CATALOG`). Every existing test keeps `none`, so none
/// of them sees catalog entries; `sample` is a small deterministic catalog decoded through the real
/// loader, so later content changes cannot break E2E.
enum UITestCatalog: String, CaseIterable, Sendable {
    case none, sample

    func makeSource() -> any CatalogSource {
        switch self {
        case .none: StaticCatalogSource()
        case .sample: UITestCatalogSample()
        }
    }
}

/// Seven concepts for pl ← ru only; any other pair has no catalog.
struct UITestCatalogSample: CatalogSource {
    func load() throws -> CatalogBundle {
        try CatalogLoader.decode(concepts: Data(Self.concepts.utf8),
                                 terms: ["pl": Data(Self.termsPL.utf8)],
                                 glosses: ["ru": Data(Self.glossesRU.utf8)])
    }

    // l10n:data-begin sample catalog (domain data, never localized)
    static let concepts = """
    { "version": 1, "concepts": [
      { "id": "water.noun", "level": "A1", "topic": "food", "pos": "noun", "rank": 1 },
      { "id": "house.noun", "level": "A1", "topic": "home", "pos": "noun", "rank": 2 },
      { "id": "bread.noun", "level": "A1", "topic": "food", "pos": "noun", "rank": 3 },
      { "id": "cat.noun", "level": "A1", "topic": "nature", "pos": "noun", "rank": 4 },
      { "id": "mother.noun", "level": "A1", "topic": "people", "pos": "noun", "rank": 5 },
      { "id": "train.noun", "level": "A1", "topic": "travel", "pos": "noun", "rank": 6 },
      { "id": "apple.noun", "level": "A1", "topic": "food", "pos": "noun", "rank": 7 }
    ] }
    """

    static let termsPL = """
    { "version": 1, "language": "pl", "entries": [
      { "id": "water.noun", "term": "woda", "example": "Piję wodę." },
      { "id": "house.noun", "term": "dom", "example": "To jest nasz dom." },
      { "id": "bread.noun", "term": "chleb", "example": "Kupuję chleb." },
      { "id": "cat.noun", "term": "kot", "example": "Kot siedzi przy oknie." },
      { "id": "mother.noun", "term": "mama", "example": "Moja mama jest w domu." },
      { "id": "train.noun", "term": "pociąg", "example": "Pociąg jedzie szybko." },
      { "id": "apple.noun", "term": "jabłko", "example": "Jem czerwone jabłko." }
    ] }
    """

    static let glossesRU = """
    { "version": 1, "language": "ru", "entries": [
      { "id": "water.noun", "gloss": "вода", "example": "Я пью воду." },
      { "id": "house.noun", "gloss": "дом", "example": "Это наш дом." },
      { "id": "bread.noun", "gloss": "хлеб", "example": "Я покупаю хлеб." },
      { "id": "cat.noun", "gloss": "кот", "example": "Кот сидит у окна." },
      { "id": "mother.noun", "gloss": "мама", "example": "Моя мама дома." },
      { "id": "train.noun", "gloss": "поезд", "example": "Поезд едет быстро." },
      { "id": "apple.noun", "gloss": "яблоко", "example": "Я ем красное яблоко." }
    ] }
    """
    // l10n:data-end
}
#endif
