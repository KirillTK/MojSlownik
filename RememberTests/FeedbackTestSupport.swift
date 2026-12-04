import Foundation
@testable import Remember

enum FeedbackFixtures {
    static func image(_ byteCount: Int = 10) -> FeedbackAttachment {
        FeedbackAttachment(kind: .image, payload: .data(Data(count: byteCount)), byteCount: byteCount,
                           mimeType: "image/jpeg", fileExtension: "jpg")
    }

    static func video(byteCount: Int = 100, ext: String = "mov") -> FeedbackAttachment {
        FeedbackAttachment(kind: .video, payload: .file(URL(fileURLWithPath: "/tmp/video.\(ext)")),
                           byteCount: byteCount, mimeType: ext == "mp4" ? "video/mp4" : "video/quicktime",
                           fileExtension: ext, duration: 3)
    }

    static let context = FeedbackContext(appVersion: "1.0", build: "1", osVersion: "18.2.0",
                                         deviceModel: "iPhone17,1", locale: "ru_RU", uiLanguage: "ru",
                                         pair: .init(term: "pl", translation: "ru"))
}

/// A backend whose failures are scripted per call; an optional gate suspends uploads until released.
@MainActor
final class ScriptedFeedbackBackend: FeedbackSubmitting {
    struct Failure: Error {}

    private(set) var calls: [StaticFeedbackBackend.Call] = []
    private(set) var rows: [FeedbackRow] = []
    var failCreate: Error?
    /// Slot -> error thrown the first time that slot is uploaded.
    var uploadFailures: [Int: Error] = [:]
    var failComplete: Error?
    var gateUploads = false
    private var gates: [CheckedContinuation<Void, Never>] = []

    var uploadedSlots: [Int] {
        calls.compactMap { if case .upload(_, let slot) = $0 { slot } else { nil } }
    }
    var completeCalls: Int { calls.filter { if case .complete = $0 { true } else { false } }.count }
    var createCalls: Int { calls.filter { if case .create = $0 { true } else { false } }.count }

    func createFeedback(_ row: FeedbackRow) async throws {
        calls.append(.create(row.id))
        rows.append(row)
        if let failCreate { throw failCreate }
    }

    func upload(_ file: FeedbackUpload, userID: UUID) async throws {
        calls.append(.upload(feedbackID: file.feedbackID, slot: file.slot))
        if gateUploads { await withCheckedContinuation { gates.append($0) } }
        if let error = uploadFailures.removeValue(forKey: file.slot) { throw error }
    }

    func complete(feedbackID: UUID) async throws {
        calls.append(.complete(feedbackID))
        if let failComplete {
            self.failComplete = nil
            throw failComplete
        }
    }

    func releaseGate() {
        gateUploads = false
        gates.forEach { $0.resume() }
        gates.removeAll()
    }

    var feedbackIDs: Set<UUID> {
        Set(calls.map {
            switch $0 {
            case .create(let id), .complete(let id): id
            case .upload(let id, _): id
            }
        })
    }
}
