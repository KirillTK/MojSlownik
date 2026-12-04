import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// A picked video copied into the app's temp directory (the picker's own URL is only valid inside the
/// transfer closure). Deleted when the draft removes or clears it.
struct FeedbackVideoFile: Transferable {
    let url: URL

    static var directory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("feedback", isDirectory: true)
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { file in
            SentTransferredFile(file.url)
        } importing: { received in
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let destination = directory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: destination)
            return FeedbackVideoFile(url: destination)
        }
    }

    /// Removes the temp file of a video attachment; images have none.
    static func discard(_ attachment: FeedbackAttachment) {
        guard let url = attachment.fileURL, url.deletingLastPathComponent() == directory else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
