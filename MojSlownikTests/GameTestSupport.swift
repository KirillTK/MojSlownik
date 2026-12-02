import Foundation
@testable import MojSlownik

enum GameTestSupport {
    /// The `wordGames` fixture words, oldest first (the stable game order).
    static let wordGamesPairs: [(term: String, translation: String)] = [
        ("ryba", "рыба"), ("ser", "сыр"), ("mleko", "молоко"), ("książka", "книга"), // l10n:data
        ("chleb", "хлеб"), ("woda", "вода"), ("dom", "дом"), ("kot", "кот") // l10n:data
    ]

    static func word(_ term: String, _ translation: String, age: Int) -> GameWord {
        GameWord(id: UUID(), term: term, translation: translation, createdAt: Date(timeIntervalSince1970: Double(age)))
    }

    static func words(_ pairs: [(term: String, translation: String)]) -> [GameWord] {
        pairs.enumerated().map { word($0.element.term, $0.element.translation, age: $0.offset) }
    }

    static func numbered(_ count: Int) -> [GameWord] {
        (0..<count).map { word("t\($0)", "r\($0)", age: $0) }
    }

    static func pool(_ count: Int) -> GamePool { .make(targets: numbered(count)) }

    static var wordGamesPool: GamePool { .make(targets: words(wordGamesPairs)) }
}

extension Result {
    var failureValue: Failure? { if case .failure(let error) = self { error } else { nil } }
    var successValue: Success? { if case .success(let value) = self { value } else { nil } }
}
