import Foundation

/// The row created first (client-generated id, so a retry is idempotent). `user_id` and `status` are set
/// by the database, never by the client.
struct FeedbackRow: Encodable, Equatable, Sendable {
    let id: UUID
    let category: String
    let message: String
    let context: FeedbackContext
    let attachmentCount: Int

    enum CodingKeys: String, CodingKey {
        case id, category, message, context, attachmentCount = "attachment_count"
    }
}

struct FeedbackUpload: Equatable, Sendable {
    let feedbackID: UUID
    let slot: Int
    let payload: FeedbackAttachment.Payload
    let mimeType: String
    let fileExtension: String

    /// `<user_id>/<feedback_id>/<slot>.<ext>`, lowercase (the storage policy regex is lowercase hex).
    func objectPath(userID: UUID) -> String {
        "\(userID.uuidString.lowercased())/\(feedbackID.uuidString.lowercased())/\(slot).\(fileExtension)"
    }
}

enum FeedbackOperation: String, Sendable {
    case create, upload, complete
}

/// The object already exists (a retry of a slot that did upload): the store treats it as uploaded.
enum FeedbackUploadError: Error { case alreadyExists }
/// The server rejected the content (check_violation, 23514): not retryable.
enum FeedbackSendError: Error { case rejected }

/// What the store needs from the network; Backend/ implements it over Supabase.
@MainActor
protocol FeedbackSubmitting: AnyObject {
    func createFeedback(_ row: FeedbackRow) async throws
    func upload(_ file: FeedbackUpload, userID: UUID) async throws
    func complete(feedbackID: UUID) async throws
}

/// Network-free backend for previews, the unit-test host and UI tests; records every call.
@MainActor
final class StaticFeedbackBackend: FeedbackSubmitting {
    enum Call: Equatable {
        case create(UUID)
        case upload(feedbackID: UUID, slot: Int)
        case complete(UUID)
    }

    struct Failure: Error {}

    private(set) var calls: [Call] = []
    /// The first call of this operation throws a transient error, later calls succeed.
    var failsOnceAt: FeedbackOperation?
    /// Every call of this operation throws `FeedbackSendError.rejected`.
    var rejectAt: FeedbackOperation?
    var uploadDelay: Duration = .zero

    init(failsOnceAt: FeedbackOperation? = nil, rejectAt: FeedbackOperation? = nil) {
        self.failsOnceAt = failsOnceAt
        self.rejectAt = rejectAt
    }

    func createFeedback(_ row: FeedbackRow) async throws {
        calls.append(.create(row.id))
        try check(.create)
    }

    func upload(_ file: FeedbackUpload, userID: UUID) async throws {
        calls.append(.upload(feedbackID: file.feedbackID, slot: file.slot))
        if uploadDelay > .zero { try await Task.sleep(for: uploadDelay) }
        try check(.upload)
    }

    func complete(feedbackID: UUID) async throws {
        calls.append(.complete(feedbackID))
        try check(.complete)
    }

    private func check(_ operation: FeedbackOperation) throws {
        if rejectAt == operation { throw FeedbackSendError.rejected }
        if failsOnceAt == operation {
            failsOnceAt = nil
            throw Failure()
        }
    }
}
