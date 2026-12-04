import Foundation
import Observation

/// The deferred commit behind "I already know this". The entry is written only when the undo
/// window ends, another entry replaces it, the session view disappears or the scene leaves
/// `.active`. Undo inside the window therefore writes nothing: no word, no tombstone, no
/// membership. One controller per flashcard session.
@MainActor
@Observable
final class CatalogUndoController {
    /// The entry whose banner is shown (nil = no banner).
    private(set) var bannerEntry: CatalogEntry?
    /// The message of the last failed commit.
    private(set) var lastError: String?

    @ObservationIgnored private var pending: CatalogEntry?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private let window: Duration
    @ObservationIgnored private let voiceOverWindow: Duration
    @ObservationIgnored private let isVoiceOverRunning: () -> Bool
    @ObservationIgnored private let sleep: (Duration) async throws -> Void
    @ObservationIgnored private let commit: (CatalogEntry) throws -> Void

    init(window: Duration, voiceOverWindow: Duration = .seconds(10),
         isVoiceOverRunning: @escaping () -> Bool,
         sleep: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
         commit: @escaping (CatalogEntry) throws -> Void) {
        self.window = window
        self.voiceOverWindow = voiceOverWindow
        self.isVoiceOverRunning = isVoiceOverRunning
        self.sleep = sleep
        self.commit = commit
    }

    /// The window in effect right now (VoiceOver users get the longer one).
    var currentWindow: Duration { isVoiceOverRunning() ? max(window, voiceOverWindow) : window }

    /// Starts the undo window for `entry`. A previous pending entry is committed first.
    func markKnown(_ entry: CatalogEntry) {
        commitPending()
        pending = entry
        bannerEntry = entry
        let duration = currentWindow
        let sleep = self.sleep
        timer = Task { [weak self] in
            try? await sleep(duration)
            // A stale timer (cancelled, or the pending entry changed) must never commit.
            guard !Task.isCancelled, let self, self.pending?.id == entry.id else { return }
            self.commitPending()
        }
    }

    /// Takes the pending entry back. nil when nothing is pending (it was just committed).
    @discardableResult
    func undo() -> CatalogEntry? {
        timer?.cancel()
        timer = nil
        guard let entry = pending else {
            bannerEntry = nil
            return nil
        }
        pending = nil
        bannerEntry = nil
        return entry
    }

    /// Writes the pending entry and hides the banner. Idempotent.
    func commitPending() {
        timer?.cancel()
        timer = nil
        bannerEntry = nil
        guard let entry = pending else { return }
        pending = nil
        do {
            try commit(entry)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// A swipe on the banner dismisses it, which commits.
    func dismissBanner() {
        commitPending()
    }

    func clearError() {
        lastError = nil
    }
}
