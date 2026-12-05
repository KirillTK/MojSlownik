import Foundation

/// Feedback topic; the raw value is the `public.feedback.category` value.
enum FeedbackCategory: String, CaseIterable, Sendable {
    case bug, idea, translation, other

    var title: LocalizedStringResource {
        switch self {
        case .bug: "Bug"
        case .idea: "Idea"
        case .translation: "Translation"
        case .other: "Other"
        }
    }
}

/// Limits shared by the draft, the media processor and the server (migration 20261204120000_feedback.sql).
enum FeedbackLimits {
    static let maxMessage = 2000
    static let maxImages = 5
    static let maxVideos = 1
    /// Per file, screenshots and video alike (bucket file_size_limit, migration 20261205130000).
    static let maxVideoMegabytes = 15
    static let maxVideoBytes = maxVideoMegabytes * 1024 * 1024
    static let maxImageBytes = maxVideoBytes
    static let maxImageSide = 2048
    /// Server object name of the single video slot (images use 1...maxImages).
    static let videoSlot = 6
}

/// One file ready to upload: a re-encoded JPEG screenshot (`data`) or a video copied to a temp file.
struct FeedbackAttachment: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable { case image, video }
    enum Payload: Equatable, Sendable {
        case data(Data)
        case file(URL)
    }

    let id: UUID
    let kind: Kind
    let payload: Payload
    let byteCount: Int
    let mimeType: String
    let fileExtension: String
    let thumbnail: Data?
    let duration: TimeInterval?

    init(id: UUID = UUID(), kind: Kind, payload: Payload, byteCount: Int, mimeType: String,
         fileExtension: String, thumbnail: Data? = nil, duration: TimeInterval? = nil) {
        self.id = id
        self.kind = kind
        self.payload = payload
        self.byteCount = byteCount
        self.mimeType = mimeType
        self.fileExtension = fileExtension
        self.thumbnail = thumbnail
        self.duration = duration
    }

    /// The temp file of a video, if any.
    var fileURL: URL? {
        if case .file(let url) = payload { return url }
        return nil
    }
}

enum FeedbackAddOutcome: Equatable, Sendable {
    case added, overLimit, videoTooLarge
}

/// The editable feedback: pure value logic (limits, clamping, slot assignment), no I/O.
struct FeedbackDraft: Equatable {
    var category: FeedbackCategory = .bug
    private(set) var message = ""
    private(set) var attachments: [FeedbackAttachment] = []

    var canSend: Bool {
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Length in Unicode scalars, the unit of Postgres `char_length` (the server CHECK).
    var messageLength: Int { message.unicodeScalars.count }

    /// Clamps to `FeedbackLimits.maxMessage` scalars, cutting at the last whole `Character` that fits.
    mutating func setMessage(_ text: String) {
        message = Self.clamp(text)
    }

    static func clamp(_ text: String) -> String {
        guard text.unicodeScalars.count > FeedbackLimits.maxMessage else { return text }
        var result = ""
        var used = 0
        for character in text {
            let size = character.unicodeScalars.count
            if used + size > FeedbackLimits.maxMessage { break }
            result.append(character)
            used += size
        }
        return result
    }

    var imageCount: Int { attachments.filter { $0.kind == .image }.count }
    var videoCount: Int { attachments.filter { $0.kind == .video }.count }
    var remainingImages: Int { max(0, FeedbackLimits.maxImages - imageCount) }
    var remainingVideos: Int { max(0, FeedbackLimits.maxVideos - videoCount) }

    mutating func add(_ attachment: FeedbackAttachment) -> FeedbackAddOutcome {
        switch attachment.kind {
        case .image:
            guard remainingImages > 0 else { return .overLimit }
        case .video:
            guard attachment.byteCount <= FeedbackLimits.maxVideoBytes else { return .videoTooLarge }
            guard remainingVideos > 0 else { return .overLimit }
        }
        attachments.append(attachment)
        return .added
    }

    @discardableResult
    mutating func remove(id: UUID) -> FeedbackAttachment? {
        guard let index = attachments.firstIndex(where: { $0.id == id }) else { return nil }
        return attachments.remove(at: index)
    }

    /// Server slots: screenshots in order 1...5, the video 6.
    func slots() -> [(slot: Int, attachment: FeedbackAttachment)] {
        var result: [(slot: Int, attachment: FeedbackAttachment)] = []
        var next = 1
        for attachment in attachments where attachment.kind == .image {
            result.append((next, attachment))
            next += 1
        }
        if let video = attachments.first(where: { $0.kind == .video }) {
            result.append((FeedbackLimits.videoSlot, video))
        }
        return result
    }
}
