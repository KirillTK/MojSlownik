import SwiftData
import XCTest
@testable import MojSlownik

/// Set folders are system folders: filled only by the catalog, never renamed, deleted, reordered or edited by hand.
@MainActor
final class CatalogFolderRulesTests: XCTestCase {
    private typealias F = CatalogFixtures
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var container: ModelContainer!
    private let workspace = WorkspaceContext.legacy

    override func setUpWithError() throws {
        container = try F.container()
    }

    private func addSet(_ id: String, topic: WordCategory, term: String) throws -> CatalogAddResult {
        try CatalogWordStore.add(F.entry(id, topic: topic, term: term, gloss: "g-\(term)"), known: false,
                                 workspace: workspace, container: container, now: now)
    }

    private func setFolderID(_ raw: String) -> UUID { CatalogFolderID.make(workspaceID: workspace.id, setRawValue: raw) }

    func testRenameAndDeleteOfASetThrowAndChangeNothing() throws {
        _ = try addSet("a", topic: .food, term: "woda")
        let id = setFolderID("a1.food")
        XCTAssertThrowsError(try FolderStore.rename(id: id, name: "Mine", context: container.mainContext)) {
            XCTAssertEqual($0 as? FolderStore.StoreError, .setFolderManaged)
        }
        XCTAssertThrowsError(try FolderStore.delete(id: id, container: container)) {
            XCTAssertEqual($0 as? FolderStore.StoreError, .setFolderManaged)
        }
        let folder = try XCTUnwrap(ModelContext(container).fetch(FetchDescriptor<WordFolder>()).first)
        XCTAssertTrue(folder.isActive)
        XCTAssertEqual(folder.name, "a1.food")
        XCTAssertTrue(try ModelContext(container).fetch(FetchDescriptor<FolderMembership>()).allSatisfy(\.isActive))
    }

    func testReorderTakesUserFoldersOnly() throws {
        _ = try addSet("a", topic: .food, term: "woda")
        let first = try FolderStore.create(name: "One", container: container, now: now)
        let second = try FolderStore.create(name: "Two", container: container, now: now)
        try FolderStore.reorder(ids: [second.id, first.id], container: container, now: now)
        XCTAssertThrowsError(try FolderStore.reorder(ids: [first.id, second.id, setFolderID("a1.food")],
                                                    container: container, now: now))
        let listed = try FolderStore.folders(in: container.mainContext).map(\.name)
        XCTAssertEqual(listed, ["Two", "One", "a1.food"], "user folders first, then the sets")
    }

    func testAUserFolderMayBeNamedLikeASet() throws {
        _ = try addSet("a", topic: .food, term: "woda")
        XCTAssertNoThrow(try FolderStore.create(name: "a1.food", container: container, now: now))
        XCTAssertNoThrow(try FolderStore.create(name: CatalogSetKey(level: .a1, topic: .food).displayName,
                                                container: container, now: now))
    }

    func testManualMembershipAndScanPathsRefuseASetFolder() throws {
        let result = try addSet("a", topic: .food, term: "woda")
        let setID = setFolderID("a1.food")
        let manual = Word(russian: "кот", polish: "kot", side: .term, createdAt: now)
        manual.workspaceID = workspace.id
        container.mainContext.insert(manual)
        try container.mainContext.save()
        for included in [true, false] {
            XCTAssertThrowsError(try FolderStore.setMembership(wordID: manual.persistentModelID, folderID: setID,
                                                               included: included, container: container)) {
                XCTAssertEqual($0 as? FolderStore.StoreError, .setFolderManaged)
            }
        }
        let entry = WordEntry(term: "kot", translation: "кот", enteredSide: .term)
        XCTAssertThrowsError(try ScanWordStore.add(entry, folderID: setID, workspace: workspace, container: container))
        XCTAssertThrowsError(try ScanWordStore.toggle(entry, category: .nature, folderID: setID, workspace: workspace,
                                                      container: container))
        XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<FolderMembership>()).count, 1)
        XCTAssertEqual(result.wordID, try ModelContext(container).fetch(FetchDescriptor<FolderMembership>()).first?.wordID)
    }

    func testRemoveFromAllFoldersKeepsSetMembershipButWordDeletionTombstonesAll() throws {
        let result = try addSet("a", topic: .food, term: "woda")
        let user = try FolderStore.create(name: "Mine", container: container, now: now)
        let word = try XCTUnwrap(container.mainContext.model(for: result.modelID) as? Word)
        try FolderStore.setMembership(wordID: result.modelID, folderID: user.id, included: true,
                                      container: container, now: now)
        try FolderStore.removeFromAllFolders(wordID: result.modelID, context: container.mainContext, now: now)
        let active = try ModelContext(container).fetch(FetchDescriptor<FolderMembership>()).filter(\.isActive)
        XCTAssertEqual(active.map(\.folderID), [setFolderID("a1.food")])
        try ScanWordStore.delete(wordID: result.modelID, container: container, now: now)
        XCTAssertTrue(try ModelContext(container).fetch(FetchDescriptor<FolderMembership>()).allSatisfy { !$0.isActive })
        XCTAssertNotNil(word.uuid)
    }

    func testLibraryListsUserFoldersThenSetsInTopicOrderWithDisplayNames() throws {
        _ = try addSet("h", topic: .home, term: "dom")
        _ = try addSet("f", topic: .food, term: "woda")
        _ = try FolderStore.create(name: "Mine", container: container, now: now)
        let library = FolderLibraryStore(repository: SwiftDataFolderRepository(container: container))
        library.workspaceID = workspace.id
        try library.load()
        XCTAssertEqual(library.options.map(\.name), ["Mine", "A1 · Food & drinks", "A1 · Home"])
        XCTAssertEqual(library.userOptions.map(\.name), ["Mine"])
        XCTAssertEqual(library.setOptions.map { $0.catalogSet?.rawValue }, ["a1.food", "a1.home"])
        XCTAssertEqual(library.setSections.map(\.level), [.a1])
        XCTAssertThrowsError(try library.rename(id: setFolderID("a1.food"), name: "x"))
        XCTAssertThrowsError(try library.delete(id: setFolderID("a1.home")))
    }

    func testAddingACatalogWordReloadsTheFolderListWithoutAnExplicitLoad() throws {
        let resources = try AppResources(configuration: ModelConfiguration(isStoredInMemoryOnly: true),
                                         defaults: UserDefaults(suiteName: "CatalogFolderReload.\(UUID().uuidString)")!,
                                         catalogSource: F.source([F.entry("a", topic: .food, term: "woda")]))
        try WorkspaceCatalog.ensure(term: "pl", translation: "ru", context: resources.container.mainContext)
        try resources.workspaces.load()
        XCTAssertTrue(resources.folders.options.isEmpty)
        let entry = try XCTUnwrap(resources.catalog.entries(
            for: try XCTUnwrap(resources.workspaces.active), storedWords: [], excluding: [], limit: 1).first)
        try resources.vocabulary.addCatalogWord(entry, known: false)
        XCTAssertEqual(resources.folders.options.compactMap { $0.catalogSet?.rawValue }, ["a1.food"])
    }

    func testFolderCountAchievementIgnoresSetsAndDeletedFolders() throws {
        _ = try addSet("a", topic: .food, term: "woda")
        let user = try FolderStore.create(name: "Mine", container: container, now: now)
        let gone = try FolderStore.create(name: "Gone", container: container, now: now)
        try FolderStore.delete(id: gone.id, container: container, now: now)
        let all = try ModelContext(container).fetch(FetchDescriptor<WordFolder>())
        XCTAssertEqual(all.count, 3)
        XCTAssertEqual(AchievementMetrics.userFolderCount(all), 1)
        XCTAssertNotNil(user.id)
    }
}
