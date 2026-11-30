import Foundation
import Observation

/// Read-only access to the bundled word catalog, joined per language pair. Injected once at the
/// app root. It never writes SwiftData: words are created through `VocabularyStore.addCatalogWord`.
/// The files load once in `init` (before any view exists), and the per-pair cache is not observed,
/// so no observed state changes while a view body runs.
@MainActor
@Observable
final class CatalogStore {
    struct TopicSummary: Equatable, Identifiable {
        let topic: WordCategory
        /// Entries of the topic the user already has as an active word.
        let met: Int
        let total: Int

        var id: String { topic.stableID }
    }

    /// How long "I already know this" can be undone.
    @ObservationIgnored let undoWindow: Duration
    @ObservationIgnored private var bundle = CatalogBundle.empty
    @ObservationIgnored private var cache: [String: PairCatalog?] = [:]

    init(source: any CatalogSource, logger: (any AppLogging)? = nil, undoWindow: Duration = .seconds(4)) {
        self.undoWindow = undoWindow
        do {
            bundle = try source.load()
        } catch {
            // Domain and code only. The app then behaves as if there were no catalog.
            (logger ?? NoopAppLogger()).log(.storageFailed, error: error, [.operation: .name("catalog_load")])
        }
    }

    func catalog(term: String, translation: String) -> PairCatalog? {
        let key = "\(term)>\(translation)"
        if let cached = cache[key] { return cached }
        let joined = CatalogLoader.join(bundle, term: term, translation: translation)
        cache[key] = .some(joined)
        return joined
    }

    func hasCatalog(_ pair: LanguagePair) -> Bool {
        catalog(term: pair.term.code, translation: pair.translation.code) != nil
    }

    /// The next entries for the workspace in planner order. `storedWords` are the raw query rows
    /// (all workspaces, active and soft-deleted); they are scoped here, so Today and the session
    /// agree on which entries are blocked.
    func entries(for workspace: WorkspaceStore.Option, storedWords: [Word], excluding: Set<String>,
                 limit: Int) -> [CatalogEntry] {
        guard limit > 0, let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else {
            return []
        }
        return CatalogPlanner.next(catalog, presence: presence(workspace, storedWords, catalog: catalog),
                                   topics: workspace.catalogTopics, excluding: excluding, limit: limit)
    }

    /// Per selectable topic: entries met and entries in total. Empty without a catalog.
    func topicSummaries(for workspace: WorkspaceStore.Option, storedWords: [Word]) -> [TopicSummary] {
        guard let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else { return [] }
        let presence = presence(workspace, storedWords, catalog: catalog)
        return catalog.topics.map {
            TopicSummary(topic: $0, met: CatalogPlanner.metCount(catalog, topic: $0, presence: presence),
                         total: catalog.entries(topic: $0).count)
        }
    }

    /// Every set of the pair's catalog with its counts, in display order (`.other` last). Empty
    /// without a catalog. Sets are virtual: no folder is needed for a set to be listed.
    func setSummaries(for workspace: WorkspaceStore.Option, storedWords: [Word]) -> [CatalogSetSummary] {
        guard let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else { return [] }
        return CatalogSetProgress.summaries(catalog, workspaceWords: scoped(workspace, storedWords))
    }

    /// The entries of one set with their word and status.
    func setItems(for workspace: WorkspaceStore.Option, set: CatalogSetKey, storedWords: [Word]) -> [CatalogSetItem] {
        guard let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else { return [] }
        return CatalogSetProgress.items(catalog, set: set, workspaceWords: scoped(workspace, storedWords))
    }

    /// The next available entries of one set in rank order.
    func setEntries(for workspace: WorkspaceStore.Option, set: CatalogSetKey, storedWords: [Word],
                    excluding: Set<String>, limit: Int) -> [CatalogEntry] {
        guard limit > 0, let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else {
            return []
        }
        return CatalogPlanner.next(catalog, presence: presence(workspace, storedWords, catalog: catalog),
                                   topics: [], excluding: excluding, set: set, limit: limit)
    }

    /// The workspace's active words that belong to the set's entries.
    func setWords(for workspace: WorkspaceStore.Option, set: CatalogSetKey, storedWords: [Word]) -> [Word] {
        setItems(for: workspace, set: set, storedWords: storedWords).compactMap(\.word)
    }

    /// The set's entries when `set` is given, else the whole catalog in planner order. Feeds session
    /// intros and the replacement after "I already know this".
    func nextEntries(for workspace: WorkspaceStore.Option, set: CatalogSetKey?, storedWords: [Word],
                     excluding: Set<String>, limit: Int) -> [CatalogEntry] {
        if let set {
            return setEntries(for: workspace, set: set, storedWords: storedWords, excluding: excluding, limit: limit)
        }
        return entries(for: workspace, storedWords: storedWords, excluding: excluding, limit: limit)
    }

    /// Whether the entry can still be introduced (no word blocks it), for an intro already queued.
    func isAvailable(_ entry: CatalogEntry, for workspace: WorkspaceStore.Option, storedWords: [Word]) -> Bool {
        availability(for: workspace, storedWords: storedWords)(entry)
    }

    /// `isAvailable` for many entries: reads the words once (presence), then answers per entry. Call it
    /// outside a view body: it touches every word of the workspace.
    func availability(for workspace: WorkspaceStore.Option, storedWords: [Word]) -> (CatalogEntry) -> Bool {
        guard let catalog = catalog(term: workspace.termCode, translation: workspace.translationCode) else {
            return { _ in false }
        }
        let presence = presence(workspace, storedWords, catalog: catalog)
        let termCode = catalog.termCode
        return { CatalogPlanner.isAvailable($0, presence: presence, termCode: termCode) }
    }

    private func scoped(_ workspace: WorkspaceStore.Option, _ storedWords: [Word]) -> [Word] {
        storedWords.filter { $0.effectiveWorkspaceID == workspace.id }
    }

    private func presence(_ workspace: WorkspaceStore.Option, _ storedWords: [Word],
                          catalog: PairCatalog) -> CatalogPlanner.Presence {
        CatalogPlanner.presence(workspaceWords: scoped(workspace, storedWords), termCode: catalog.termCode)
    }
}
