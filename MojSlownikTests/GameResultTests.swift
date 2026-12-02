import XCTest
@testable import MojSlownik

final class GameResultTests: XCTestCase {
    private func result(kind: GameKind = .trueFalse, correct: [UUID] = [], missed: [UUID] = []) -> GameResult {
        GameResult(kind: kind, score: 0, stats: .trueFalse(answers: 0, correct: 0, bestStreak: 0, maxMultiplier: 1),
                   correctWordIDs: correct, missedWordIDs: missed, elapsed: 0)
    }

    func testKnowledgeStepsMissWinsOverCorrect() {
        let both = UUID(), onlyCorrect = UUID(), onlyMissed = UUID()
        let steps = result(correct: [both, onlyCorrect], missed: [both, onlyMissed]).knowledgeSteps
        XCTAssertEqual(steps, [both: -1, onlyCorrect: 1, onlyMissed: -1])
    }

    func testAWordCorrectThreeTimesIsOneQuarter() {
        var round = TrueFalseRound(pool: GameTestSupport.pool(2), config: GameConfig(roundSeconds: 60))
        round.start(at: 0)
        for index in 0..<9 { round.answer(round.prompt!.isTrue, at: Double(index) * 0.1) }
        let result = round.result()
        XCTAssertEqual(result.correctWordIDs.count, 2)
        XCTAssertEqual(Set(result.knowledgeSteps.values), [1])
        XCTAssertEqual(result.knowledgeSteps.count, 2)
    }

    func testMemoryGivesNoKnowledgeSteps() {
        let id = UUID()
        XCTAssertTrue(result(kind: .memory, correct: [id], missed: [id]).knowledgeSteps.isEmpty)
    }

    func testStepsNeverIncludeFillerIDs() {
        let targets = GameTestSupport.numbered(3)
        let filler = (3..<9).map { GameTestSupport.word("f\($0)", "g\($0)", age: $0) }
        let pool = GamePool.make(targets: targets, filler: filler)
        var round = TrueFalseRound(pool: pool, config: GameConfig(roundSeconds: 60, order: .shuffled(seed: 3)))
        round.start(at: 0)
        for index in 0..<30 {
            round.answer(index.isMultiple(of: 4) ? !round.prompt!.isTrue : round.prompt!.isTrue, at: Double(index) * 0.1)
        }
        let ids = Set(round.result().knowledgeSteps.keys)
        XCTAssertFalse(ids.isEmpty)
        XCTAssertTrue(ids.isSubset(of: pool.targetIDs))
    }

    func testIsBetterForBothOrders() {
        XCTAssertFalse(GameResult.isBetter(500, than: nil, order: .higherIsBetter), "first result")
        XCTAssertFalse(GameResult.isBetter(5, than: nil, order: .lowerIsBetter))
        XCTAssertTrue(GameResult.isBetter(101, than: 100, order: .higherIsBetter))
        XCTAssertFalse(GameResult.isBetter(100, than: 100, order: .higherIsBetter))
        XCTAssertFalse(GameResult.isBetter(0, than: 0, order: .higherIsBetter), "zero never beats")
        XCTAssertTrue(GameResult.isBetter(9, than: 10, order: .lowerIsBetter))
        XCTAssertFalse(GameResult.isBetter(10, than: 10, order: .lowerIsBetter))
        XCTAssertFalse(GameResult.isBetter(11, than: 10, order: .lowerIsBetter))
    }

    func testAccuracyPercents() {
        XCTAssertEqual(GameStats.trueFalse(answers: 0, correct: 0, bestStreak: 0, maxMultiplier: 1).accuracyPercent, 0)
        XCTAssertEqual(GameStats.trueFalse(answers: 3, correct: 2, bestStreak: 0, maxMultiplier: 1).accuracyPercent, 67)
        XCTAssertEqual(GameStats.timedPairs(matches: 3, mistakes: 1, averagePairSeconds: 2).accuracyPercent, 75)
        XCTAssertEqual(GameStats.memory(moves: 8, pairs: 6).accuracyPercent, 75)
    }
}

final class GameRecordTests: XCTestCase {
    func testChartNeedsAtLeastTwoResults() {
        XCTAssertFalse(GameRecord.showsChart(historyCount: 0))
        XCTAssertFalse(GameRecord.showsChart(historyCount: 1))
        XCTAssertTrue(GameRecord.showsChart(historyCount: 2))
        XCTAssertTrue(GameRecord.showsChart(historyCount: GameRecord.historyLimit))
    }

    private let workspace = UUID()
    private let other = UUID()
    private func day(_ offset: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(offset) * 86_400) }

    func testFirstResultSetsBestWithoutANewRecord() {
        var record = GameRecord()
        let outcome = record.add(300, order: .higherIsBetter, at: day(0))
        XCTAssertFalse(outcome.isNewRecord)
        XCTAssertNil(outcome.previousBest)
        XCTAssertEqual(record.best, 300)
        XCTAssertEqual(record.plays, 1)
        let better = record.add(400, order: .higherIsBetter, at: day(1))
        XCTAssertTrue(better.isNewRecord)
        XCTAssertEqual(better.previousBest, 300)
        let worse = record.add(100, order: .higherIsBetter, at: day(2))
        XCTAssertFalse(worse.isNewRecord)
        XCTAssertEqual(worse.previousBest, 400)
        XCTAssertEqual(record.best, 400)
    }

    func testHistoryKeepsTheLastSevenOldestFirst() {
        var record = GameRecord()
        for index in 0..<10 { record.add(index * 10, order: .higherIsBetter, at: day(index)) }
        XCTAssertEqual(record.history.map(\.score), [30, 40, 50, 60, 70, 80, 90])
        XCTAssertEqual(record.plays, 10)
    }

    func testMemoryBestIsTheMinimumMoves() {
        var book = GameRecordBook()
        book.add(14, kind: .memory, workspaceID: workspace, at: day(0))
        let better = book.add(11, kind: .memory, workspaceID: workspace, at: day(1))
        book.add(13, kind: .memory, workspaceID: workspace, at: day(2))
        XCTAssertTrue(better.isNewRecord)
        XCTAssertEqual(book.record(for: .memory, workspaceID: workspace).best, 11)
    }

    func testRecordsAreIsolatedPerWorkspaceAndKind() {
        var book = GameRecordBook()
        book.add(500, kind: .trueFalse, workspaceID: workspace, at: day(0))
        XCTAssertNil(book.record(for: .trueFalse, workspaceID: other).best)
        XCTAssertNil(book.record(for: .timedPairs, workspaceID: workspace).best)
        XCTAssertEqual(book.record(for: .trueFalse, workspaceID: workspace).best, 500)
    }

    func testLastResultIsTheLatestAcrossKinds() {
        var book = GameRecordBook()
        XCTAssertNil(book.lastResult(workspaceID: workspace)?.kind)
        book.add(500, kind: .trueFalse, workspaceID: workspace, at: day(0))
        book.add(300, kind: .timedPairs, workspaceID: workspace, at: day(2))
        book.add(12, kind: .memory, workspaceID: workspace, at: day(1))
        book.add(999, kind: .trueFalse, workspaceID: other, at: day(5))
        let last = book.lastResult(workspaceID: workspace)
        XCTAssertEqual(last?.kind, .timedPairs)
        XCTAssertEqual(last?.score, 300)
    }

    func testOldOrPartialPayloadsDecodeToDefaults() throws {
        XCTAssertEqual(try JSONDecoder().decode(GameRecordBook.self, from: Data("{}".utf8)), GameRecordBook())
        let partial = Data(#"{"workspaces":{"w":{"true_false":{"best":7}}}}"#.utf8)
        let book = try JSONDecoder().decode(GameRecordBook.self, from: partial)
        XCTAssertEqual(book.workspaces["w"]?["true_false"], GameRecord(best: 7, history: [], plays: 0))
    }

    func testUnknownKindKeysAreKeptAndIgnoredOnRead() throws {
        let id = UUID()
        let json = #"{"version":1,"workspaces":{"\#(id.uuidString)":{"future_game":{"best":5,"history":[{"score":5,"playedAt":1}],"plays":1}}}}"#
        var book = try JSONDecoder().decode(GameRecordBook.self, from: Data(json.utf8))
        XCTAssertNil(book.lastResult(workspaceID: id))
        XCTAssertNil(book.record(for: .memory, workspaceID: id).best)
        book.add(8, kind: .memory, workspaceID: id, at: day(0))
        XCTAssertNotNil(book.workspaces[id.uuidString]?["future_game"], "unknown keys survive a write")
    }
}

@MainActor
final class GameRecordRepositoryTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() {
        suite = "GameRecordRepositoryTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testMissingKeyGivesAnEmptyBook() {
        XCTAssertEqual(UserDefaultsGameRecordRepository(defaults: defaults).load(), GameRecordBook())
    }

    func testRoundTripWithTwoWorkspacesAndThreeKinds() throws {
        let repository = UserDefaultsGameRecordRepository(defaults: defaults)
        var book = GameRecordBook()
        let a = UUID(), b = UUID()
        for (index, kind) in GameKind.allCases.enumerated() {
            book.add(100 + index, kind: kind, workspaceID: a, at: Date(timeIntervalSince1970: 1_800_000_000))
            book.add(200 + index, kind: kind, workspaceID: b, at: Date(timeIntervalSince1970: 1_800_000_100))
        }
        try repository.save(book)
        let loaded = UserDefaultsGameRecordRepository(defaults: defaults).load()
        XCTAssertEqual(loaded, book)
        XCTAssertEqual(loaded.record(for: .memory, workspaceID: b).best, 202)
    }

    func testCorruptBlobGivesAnEmptyBook() {
        defaults.set(Data("not json".utf8), forKey: "games.records.v1")
        XCTAssertEqual(UserDefaultsGameRecordRepository(defaults: defaults).load(), GameRecordBook())
    }

    func testUnknownVersionGivesAnEmptyBookAndTheNextSaveWritesVersionOne() throws {
        defaults.set(Data(#"{"version":99,"workspaces":{"w":{"memory":{"best":3}}}}"#.utf8), forKey: "games.records.v1")
        let repository = UserDefaultsGameRecordRepository(defaults: defaults)
        XCTAssertEqual(repository.load(), GameRecordBook())
        try repository.save(GameRecordBook(version: 99))
        let stored = try XCTUnwrap(defaults.data(forKey: "games.records.v1"))
        XCTAssertEqual(try JSONDecoder().decode(GameRecordBook.self, from: stored).version, 1)
    }
}
