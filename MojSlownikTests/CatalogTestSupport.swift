import Foundation
import SwiftData
@testable import MojSlownik

enum CatalogFixtures {
    static func entry(_ id: String, topic: WordCategory = .food, rank: Int = 1, term: String? = nil,
                      gloss: String? = nil, example: String? = nil, level: CatalogLevel = .a1) -> CatalogEntry {
        CatalogEntry(id: id, level: level, topic: topic, partOfSpeech: .noun, rank: rank,
                     term: term ?? id, example: example, gloss: gloss ?? "gloss-\(id)",
                     exampleTranslation: example == nil ? nil : "tr")
    }

    static func catalog(_ entries: [CatalogEntry], term: String = "pl", translation: String = "ru") -> PairCatalog {
        PairCatalog(termCode: term, translationCode: translation,
                    entries: entries.sorted { ($0.level, $0.rank, $0.id) < ($1.level, $1.rank, $1.id) })
    }

    /// An in-memory source with `entries` for pl ← ru.
    static func source(_ entries: [CatalogEntry]) -> StaticCatalogSource {
        var bundle = CatalogBundle()
        for entry in entries {
            bundle.concepts[entry.id] = .init(id: entry.id, level: entry.level, topic: entry.topic,
                                              partOfSpeech: entry.partOfSpeech, rank: entry.rank)
            bundle.terms["pl", default: [:]][entry.id] = .init(term: entry.term, example: entry.example)
            bundle.glosses["ru", default: [:]][entry.id] = .init(gloss: entry.gloss, example: entry.exampleTranslation)
        }
        return StaticCatalogSource(bundle: bundle)
    }

    static func container() throws -> ModelContainer {
        try ModelContainer(for: AppSchema.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
}

/// Words are Equatable-by-value inputs of the planner; this builds one in the legacy workspace.
func catalogWord(_ term: String, entryID: String? = nil, deleted: Bool = false) -> Word {
    let word = Word(entry: WordEntry(term: term, translation: "x", enteredSide: .term), pair: .polishRussian,
                    workspaceID: WorkspaceID.legacy, createdAt: Date(timeIntervalSince1970: 1_800_000_000))
    word.catalogEntryID = entryID
    if deleted { word.markDeleted(now: Date(timeIntervalSince1970: 1_800_000_100)) }
    return word
}
