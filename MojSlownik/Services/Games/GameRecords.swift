import Foundation

struct GameHistoryEntry: Codable, Equatable {
    var score: Int
    var playedAt: Date
}

/// Best score and the last results of one game in one workspace.
struct GameRecord: Codable, Equatable {
    static let historyLimit = 7
    /// The result chart needs at least two results to say anything.
    static let chartMinimum = 2

    static func showsChart(historyCount: Int) -> Bool { historyCount >= chartMinimum }

    var best: Int?
    /// The last `historyLimit` results, oldest first.
    var history: [GameHistoryEntry]
    var plays: Int

    init(best: Int? = nil, history: [GameHistoryEntry] = [], plays: Int = 0) {
        self.best = best
        self.history = history
        self.plays = plays
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        best = try container.decodeIfPresent(Int.self, forKey: .best)
        history = try container.decodeIfPresent([GameHistoryEntry].self, forKey: .history) ?? []
        plays = try container.decodeIfPresent(Int.self, forKey: .plays) ?? 0
    }

    /// The first result sets the best without counting as a new record.
    @discardableResult
    mutating func add(_ score: Int, order: ScoreOrder, at date: Date) -> (isNewRecord: Bool, previousBest: Int?) {
        let previous = best
        let isNew = GameResult.isBetter(score, than: previous, order: order)
        if previous == nil || isNew { best = score }
        history.append(GameHistoryEntry(score: score, playedAt: date))
        if history.count > Self.historyLimit { history.removeFirst(history.count - Self.historyLimit) }
        plays += 1
        return (isNew, previous)
    }
}

/// workspace uuidString → kind raw value → record. Unknown kind keys are kept and ignored on read.
struct GameRecordBook: Codable, Equatable {
    static let currentVersion = 1

    var version: Int = GameRecordBook.currentVersion
    var workspaces: [String: [String: GameRecord]] = [:]

    init(version: Int = GameRecordBook.currentVersion, workspaces: [String: [String: GameRecord]] = [:]) {
        self.version = version
        self.workspaces = workspaces
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? Self.currentVersion
        workspaces = try container.decodeIfPresent([String: [String: GameRecord]].self, forKey: .workspaces) ?? [:]
    }

    func record(for kind: GameKind, workspaceID: UUID) -> GameRecord {
        workspaces[workspaceID.uuidString]?[kind.rawValue] ?? GameRecord()
    }

    @discardableResult
    mutating func add(_ score: Int, kind: GameKind, workspaceID: UUID, at date: Date)
        -> (isNewRecord: Bool, previousBest: Int?) {
        var record = self.record(for: kind, workspaceID: workspaceID)
        let outcome = record.add(score, order: kind.scoreOrder, at: date)
        workspaces[workspaceID.uuidString, default: [:]][kind.rawValue] = record
        return outcome
    }

    /// The most recently played game of the workspace and its score.
    func lastResult(workspaceID: UUID) -> (kind: GameKind, score: Int)? {
        let records = workspaces[workspaceID.uuidString] ?? [:]
        var latest: (kind: GameKind, entry: GameHistoryEntry)?
        for (key, record) in records {
            guard let kind = GameKind(rawValue: key), let entry = record.history.last else { continue }
            if latest == nil || entry.playedAt > latest!.entry.playedAt { latest = (kind, entry) }
        }
        return latest.map { ($0.kind, $0.entry.score) }
    }
}
