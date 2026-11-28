import Foundation
import SwiftData

/// Writes to `Workspace` rows (the FolderStore pattern). Deleting a workspace is a soft delete and
/// never touches its words or folders: they stay hidden by scope and return when the pair is re-added.
@MainActor
enum WorkspaceCatalog {
    enum StoreError: LocalizedError, Equatable {
        case lastWorkspace
        case missingWorkspace
        case invalidOrder
        case invalidDailyMinutes

        var errorDescription: String? {
            switch self {
            case .lastWorkspace: String(localized: "You can’t delete the only language")
            case .missingWorkspace: String(localized: "The language no longer exists")
            case .invalidOrder: String(localized: "Couldn’t change the order of languages")
            case .invalidDailyMinutes: String(localized: "This daily time isn’t available")
            }
        }
    }

    /// Active workspaces in display order.
    static func workspaces(in context: ModelContext) throws -> [Workspace] {
        try context.fetch(FetchDescriptor<Workspace>()).filter(\.isActive).sorted(by: isOrderedBefore)
    }

    static func isOrderedBefore(_ lhs: Workspace, _ rhs: Workspace) -> Bool {
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    /// Inserts the pair, or revives its tombstone; idempotent for an active workspace. The id is
    /// looked up in any state first, so a second row with the same id is never inserted. A non-nil
    /// `dailyMinutes` is stored in the same single save (insert, revive, or an active row that differs).
    @discardableResult
    static func ensure(term: String, translation: String, dailyMinutes: Int? = nil, context: ModelContext,
                       now: Date = .now) throws -> Workspace {
        if let dailyMinutes, !DailyPlan.isAllowed(dailyMinutes) { throw StoreError.invalidDailyMinutes }
        let id = WorkspaceID.make(term: term, translation: translation)
        let all = try context.fetch(FetchDescriptor<Workspace>())
        let order = (all.filter(\.isActive).map(\.sortOrder).max() ?? -1) + 1
        if let existing = all.filter({ $0.id == id }).min(by: isPreferred) {
            if existing.isActive {
                guard let dailyMinutes, existing.dailyMinutes != dailyMinutes else { return existing }
                let previous = (existing.dailyMinutes, existing.updatedAt)
                existing.dailyMinutes = dailyMinutes
                existing.updatedAt = now
                do { try context.save() }
                catch {
                    (existing.dailyMinutes, existing.updatedAt) = previous
                    throw error
                }
                return existing
            }
            let previous = (existing.deletedAt, existing.updatedAt, existing.sortOrder, existing.dailyMinutes)
            existing.deletedAt = nil
            existing.updatedAt = now
            existing.sortOrder = order
            if let dailyMinutes { existing.dailyMinutes = dailyMinutes }
            do { try context.save() }
            catch {
                (existing.deletedAt, existing.updatedAt, existing.sortOrder, existing.dailyMinutes) = previous
                throw error
            }
            return existing
        }
        let workspace = Workspace(termLanguageCode: term, translationLanguageCode: translation,
                                  sortOrder: order, createdAt: now, dailyMinutes: dailyMinutes)
        context.insert(workspace)
        do { try context.save() }
        catch {
            // Preserve unrelated pending changes in the observed screen context.
            context.delete(workspace)
            throw error
        }
        return workspace
    }

    @discardableResult
    static func ensure(term: String, translation: String, dailyMinutes: Int? = nil, container: ModelContainer,
                       now: Date = .now) throws -> UUID {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return try ensure(term: term, translation: translation, dailyMinutes: dailyMinutes, context: context,
                          now: now).id
    }

    /// `ensure` plus what it did: a new row, an already active one, or a revived tombstone.
    static func ensureReportingOutcome(term: String, translation: String, dailyMinutes: Int? = nil,
                                       container: ModelContainer,
                                       now: Date = .now) throws -> WorkspaceEnsureResult {
        let id = WorkspaceID.make(term: term, translation: translation)
        let before = try ModelContext(container).fetch(FetchDescriptor<Workspace>()).filter { $0.id == id }
        let outcome: WorkspaceEnsureResult.Outcome =
            before.isEmpty ? .created : (before.contains(where: \.isActive) ? .existing : .restored)
        try ensure(term: term, translation: translation, dailyMinutes: dailyMinutes, container: container, now: now)
        return WorkspaceEnsureResult(id: id, outcome: outcome)
    }

    /// Sets (or clears) the daily new-word goal on every active row with the id; saves only on change.
    static func setDailyMinutes(_ minutes: Int?, id: UUID, container: ModelContainer,
                                now: Date = .now) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let targets = try context.fetch(FetchDescriptor<Workspace>()).filter { $0.isActive && $0.id == id }
        guard !targets.isEmpty else { throw StoreError.missingWorkspace }
        if let minutes, !DailyPlan.isAllowed(minutes) { throw StoreError.invalidDailyMinutes }
        var changed = false
        for workspace in targets where workspace.dailyMinutes != minutes {
            workspace.dailyMinutes = minutes
            workspace.updatedAt = now
            changed = true
        }
        if changed { try save(context) }
    }

    /// Soft delete; refuses the last active workspace.
    static func delete(id: UUID, container: ModelContainer, now: Date = .now) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let active = try context.fetch(FetchDescriptor<Workspace>()).filter(\.isActive)
        let targets = active.filter { $0.id == id }
        guard !targets.isEmpty else { throw StoreError.missingWorkspace }
        guard Set(active.map(\.id)).count > 1 else { throw StoreError.lastWorkspace }
        for workspace in targets { workspace.markDeleted(now: now) }
        try save(context)
    }

    static func reorder(ids: [UUID], container: ModelContainer, now: Date = .now) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let active = try context.fetch(FetchDescriptor<Workspace>()).filter(\.isActive)
        guard ids.count == active.count, Set(ids).count == ids.count, Set(ids) == Set(active.map(\.id)) else {
            throw StoreError.invalidOrder
        }
        for (index, id) in ids.enumerated() {
            for workspace in active where workspace.id == id && workspace.sortOrder != index {
                workspace.sortOrder = index
                workspace.updatedAt = now
            }
        }
        try save(context)
    }

    static func wordCount(workspaceID: UUID, in context: ModelContext) throws -> Int {
        WorkspaceScope.words(try context.fetch(FetchDescriptor<Word>()), workspaceID: workspaceID).count
    }

    static func folderCount(workspaceID: UUID, in context: ModelContext) throws -> Int {
        WorkspaceScope.folders(try context.fetch(FetchDescriptor<WordFolder>()), workspaceID: workspaceID).count
    }

    /// Winner among rows sharing an id: latest `lastModifiedAt`; ties the active one, then the earliest `createdAt`.
    static func isPreferred(_ lhs: Workspace, _ rhs: Workspace) -> Bool {
        if lhs.lastModifiedAt != rhs.lastModifiedAt { return lhs.lastModifiedAt > rhs.lastModifiedAt }
        if lhs.isActive != rhs.isActive { return lhs.isActive }
        return lhs.createdAt < rhs.createdAt
    }

    private static func save(_ context: ModelContext) throws {
        do { try context.save() }
        catch {
            context.rollback()
            throw error
        }
    }
}
