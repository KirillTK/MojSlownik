import Foundation
import Supabase

/// `FeedbackSubmitting` over Supabase: inserts into public.feedback, uploads to the private `feedback`
/// bucket and marks the row complete (RLS and the completion trigger live in the migration).
/// `user_id` and `status` are database-owned, so the client never sends them on insert.
@MainActor
final class SupabaseFeedbackBackend: FeedbackSubmitting {
    static let table = "feedback"
    static let bucket = "feedback"

    /// Result of classifying a PostgREST error code on insert.
    enum PostgrestOutcome: Equatable {
        /// 23505 on insert: the row of an earlier attempt exists, which is what a retry wants.
        case alreadyCreated
        case rejected
    }

    private let provider: SupabaseClientProvider

    init(provider: SupabaseClientProvider) {
        self.provider = provider
    }

    /// The exact request body `insert` sends; used by contract tests.
    nonisolated static func requestBody(_ row: FeedbackRow) throws -> Data {
        try PostgrestClient.Configuration.jsonEncoder.encode(row)
    }

    func createFeedback(_ row: FeedbackRow) async throws {
        do {
            try await provider.client.from(Self.table).insert(row, returning: .minimal).execute()
        } catch {
            switch Self.classifyPostgrest(code: (error as? PostgrestError)?.code) {
            case .alreadyCreated: return
            case .rejected: throw FeedbackSendError.rejected
            case nil: throw error
            }
        }
    }

    func upload(_ file: FeedbackUpload, userID: UUID) async throws {
        let path = file.objectPath(userID: userID)
        let options = FileOptions(contentType: file.mimeType, upsert: false)
        let storage = provider.client.storage.from(Self.bucket)
        do {
            switch file.payload {
            case .data(let data): try await storage.upload(path, data: data, options: options)
            case .file(let url): try await storage.upload(path, fileURL: url, options: options)
            }
        } catch {
            if let storageError = error as? StorageError,
               Self.classifyStorage(statusCode: storageError.statusCode, message: storageError.message) != nil {
                throw FeedbackUploadError.alreadyExists
            }
            throw error
        }
    }

    func complete(feedbackID: UUID) async throws {
        do {
            try await provider.client.from(Self.table)
                .update(["status": "complete"])
                .eq("id", value: feedbackID.uuidString.lowercased())
                .execute()
        } catch {
            if Self.classifyPostgrest(code: (error as? PostgrestError)?.code) == .rejected {
                throw FeedbackSendError.rejected
            }
            throw error
        }
    }

    /// A Storage answer meaning "this object already exists": status 409, or a "Duplicate" /
    /// "already exists" message (the status is a string and may be absent). nil = any other error.
    nonisolated static func classifyStorage(statusCode: String?, message: String?) -> FeedbackUploadError? {
        if let statusCode, let code = Int(statusCode) {
            if code == 409 { return .alreadyExists }
        }
        let text = (message ?? "").lowercased()
        if text.contains("duplicate") || text.contains("already exists") { return .alreadyExists }
        return nil
    }

    /// 23514 (check_violation) = the server refuses this content; 23505 = duplicate key (retry of an insert).
    nonisolated static func classifyPostgrest(code: String?) -> PostgrestOutcome? {
        switch code {
        case "23514": .rejected
        case "23505": .alreadyCreated
        default: nil
        }
    }
}
