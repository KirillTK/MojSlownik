import Foundation
import Observation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The feedback form: the session draft (kept while the sheet is closed, dropped on sign-out), picked
/// media, and the send pipeline create row -> upload missing files -> complete, with retry that
/// continues where it stopped.
@MainActor
@Observable
final class FeedbackStore {
    enum Phase: Equatable {
        case editing
        case sending(uploaded: Int, total: Int)
        case failed
        /// The server refused the content (check_violation): not retryable, any edit returns to `.editing`.
        case rejected
        case sent(fileCount: Int)
    }

    enum Notice: Equatable {
        case overLimit, videoTooLarge, unreadable
    }

    /// One attempt to deliver the current draft; reused by Retry, dropped by any edit.
    private struct Submission {
        let feedbackID: UUID
        var rowCreated = false
        var uploadedSlots: Set<Int> = []
    }

    private(set) var draft = FeedbackDraft()
    private(set) var phase: Phase = .editing
    private(set) var notice: Notice?

    @ObservationIgnored private let backend: any FeedbackSubmitting
    @ObservationIgnored private let logger: any AppLogging
    @ObservationIgnored private let contextProvider: () -> FeedbackContext
    @ObservationIgnored private var submission: Submission?
    @ObservationIgnored private var sendTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    /// The account the draft belongs to; a different account (or none) drops it.
    @ObservationIgnored private var draftOwner: UUID?

    init(backend: any FeedbackSubmitting, logger: (any AppLogging)? = nil,
         contextProvider: @escaping () -> FeedbackContext) {
        self.backend = backend
        self.logger = logger ?? NoopAppLogger()
        self.contextProvider = contextProvider
    }

    // MARK: - Reading

    var isSending: Bool {
        if case .sending = phase { return true }
        return false
    }

    private var isEditable: Bool {
        switch phase {
        case .editing, .failed, .rejected: true
        case .sending, .sent: false
        }
    }

    var message: String {
        get { draft.message }
        set {
            guard isEditable else { return }
            var next = draft
            next.setMessage(newValue)
            guard next.message != draft.message else { return }
            draft = next
            edited()
        }
    }

    var category: FeedbackCategory { draft.category }

    var canSend: Bool { draft.canSend && (phase == .editing || phase == .failed) }
    var canAddMore: Bool { pickerLimit > 0 }
    var pickerLimit: Int { draft.remainingImages + draft.remainingVideos }

    enum PickerKinds: Equatable { case images, videos, both }

    /// What the photo picker may offer, given the free slots.
    var pickerKinds: PickerKinds {
        if draft.remainingVideos == 0 { return .images }
        if draft.remainingImages == 0 { return .videos }
        return .both
    }

    var pickerFilter: PHPickerFilter {
        switch pickerKinds {
        case .images: .images
        case .videos: .videos
        case .both: .any(of: [.images, .videos])
        }
    }

    var limitHint: LocalizedStringResource {
        switch (draft.remainingImages, draft.remainingVideos) {
        case (0, 0): "Attachment limit reached"
        case (0, _):
            "Screenshots: \(FeedbackLimits.maxImages) of \(FeedbackLimits.maxImages). You can add \(FeedbackLimits.maxVideos) video"
        default:
            "Up to \(FeedbackLimits.maxImages) screenshots and \(FeedbackLimits.maxVideos) video up to \(FeedbackLimits.maxVideoMegabytes) MB"
        }
    }

    // MARK: - Editing

    func select(_ category: FeedbackCategory) {
        guard isEditable, draft.category != category else { return }
        draft.category = category
        edited()
    }

    func remove(_ id: UUID) {
        guard isEditable, let removed = draft.remove(id: id) else { return }
        FeedbackVideoFile.discard(removed)
        notice = nil
        edited()
    }

    /// Loads, validates and adds the picked items; shows one notice for the last problem.
    func addPicked(_ items: [PhotosPickerItem]) async {
        guard isEditable else { return }
        notice = nil
        for item in items {
            add(await Self.load(item))
        }
    }

    /// Adds one prepared attachment (or records why it could not be prepared).
    func add(_ result: Result<FeedbackAttachment, FeedbackMediaError>) {
        guard isEditable else {
            if case .success(let attachment) = result { FeedbackVideoFile.discard(attachment) }
            return
        }
        switch result {
        case .failure(.videoTooLarge):
            notice = .videoTooLarge
        case .failure(.unreadable):
            notice = .unreadable
        case .success(let attachment):
            switch draft.add(attachment) {
            case .added:
                edited()
            case .overLimit:
                notice = .overLimit
                FeedbackVideoFile.discard(attachment)
            case .videoTooLarge:
                notice = .videoTooLarge
                FeedbackVideoFile.discard(attachment)
            }
        }
    }

    private static func load(_ item: PhotosPickerItem) async -> Result<FeedbackAttachment, FeedbackMediaError> {
        do {
            if let type = item.supportedContentTypes.first(where: { $0.conforms(to: .movie) }) {
                guard let file = try await item.loadTransferable(type: FeedbackVideoFile.self) else {
                    return .failure(.unreadable)
                }
                do {
                    return .success(try await FeedbackMediaProcessor.prepareVideo(fileURL: file.url, contentType: type))
                } catch {
                    try? FileManager.default.removeItem(at: file.url)
                    throw error
                }
            }
            guard let data = try await item.loadTransferable(type: Data.self) else { return .failure(.unreadable) }
            return .success(try await Task.detached { try FeedbackMediaProcessor.prepareImage(data) }.value)
        } catch let error as FeedbackMediaError {
            return .failure(error)
        } catch {
            return .failure(.unreadable)
        }
    }

    /// Any change to the draft starts a fresh submission and leaves the failed/rejected state.
    private func edited() {
        submission = nil
        if phase == .failed || phase == .rejected { phase = .editing }
    }

    // MARK: - Sending

    func send(userID: UUID) async {
        guard canSend else { return }
        generation += 1
        let token = generation
        let current = submission ?? Submission(feedbackID: UUID())
        submission = current
        let total = draft.slots().count
        phase = .sending(uploaded: current.uploadedSlots.count, total: total)
        let task = Task { await run(userID: userID, token: token) }
        sendTask = task
        await task.value
    }

    private func isCurrent(_ token: Int) -> Bool {
        !Task.isCancelled && generation == token
    }

    private func run(userID: UUID, token: Int) async {
        guard var state = submission else { return }
        let draft = draft
        let slots = draft.slots()
        var operation = FeedbackOperation.create
        do {
            if !state.rowCreated {
                let row = FeedbackRow(id: state.feedbackID, category: draft.category.rawValue,
                                      message: draft.message, context: contextProvider(),
                                      attachmentCount: slots.count)
                try await backend.createFeedback(row)
                guard isCurrent(token) else { return }
                state.rowCreated = true
                submission = state
            }
            operation = .upload
            for item in slots where !state.uploadedSlots.contains(item.slot) {
                let upload = FeedbackUpload(feedbackID: state.feedbackID, slot: item.slot,
                                            payload: item.attachment.payload, mimeType: item.attachment.mimeType,
                                            fileExtension: item.attachment.fileExtension)
                do {
                    try await backend.upload(upload, userID: userID)
                } catch FeedbackUploadError.alreadyExists {
                    // A previous attempt stored this slot: it counts as uploaded.
                }
                guard isCurrent(token) else { return }
                state.uploadedSlots.insert(item.slot)
                submission = state
                phase = .sending(uploaded: state.uploadedSlots.count, total: slots.count)
            }
            operation = .complete
            try await backend.complete(feedbackID: state.feedbackID)
            guard isCurrent(token) else { return }
            phase = .sent(fileCount: slots.count)
            logger.log(.feedbackSent, [.category: .name(draft.category), .count: .int(slots.count)])
        } catch {
            guard isCurrent(token) else { return }
            let rejected = error is FeedbackSendError
            phase = rejected ? .rejected : .failed
            logger.log(.feedbackFailed, level: .warning, properties: [
                .operation: .name(operation),
                .count: .int(state.uploadedSlots.count),
                .reason: .name(rejected ? "rejected" : "transient"),
            ])
        }
    }

    #if DEBUG
    /// UI tests: pre-fills the session draft with generated attachments (never seeds through the UI).
    func prefill(_ attachments: [FeedbackAttachment]) {
        for attachment in attachments { add(.success(attachment)) }
    }
    #endif

    // MARK: - Leaving

    /// Done after success: the draft is cleared.
    func finish() {
        reset()
    }

    /// The signed-in account changed (nil = signed out). The draft survives only for the same account:
    /// signing in for the first time keeps it (nothing was written before), switching accounts drops it.
    func accountChanged(_ userID: UUID?) {
        defer { if userID != nil { draftOwner = userID } else { draftOwner = nil } }
        guard let userID else { return signedOut() }
        if let owner = draftOwner, owner != userID { signedOut() }
    }

    /// Sign-out: an unfinished send is cancelled and its late results are ignored; the draft is dropped.
    func signedOut() {
        sendTask?.cancel()
        generation += 1
        reset()
    }

    private func reset() {
        sendTask = nil
        for attachment in draft.attachments { FeedbackVideoFile.discard(attachment) }
        draft = FeedbackDraft()
        phase = .editing
        notice = nil
        submission = nil
    }
}
