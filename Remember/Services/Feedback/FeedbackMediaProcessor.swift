import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum FeedbackMediaError: Error, Equatable, Sendable {
    case unreadable
    case videoTooLarge
}

/// Prepares picked media for upload. Screenshots are decoded, downscaled and re-encoded as JPEG with no
/// metadata (no EXIF, GPS or TIFF fields; orientation is baked into the pixels). Videos upload unchanged.
enum FeedbackMediaProcessor {
    static let thumbnailSide = 300
    private static let qualities: [Double] = [0.8, 0.65, 0.5]

    nonisolated static func prepareImage(_ data: Data) throws -> FeedbackAttachment {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { throw FeedbackMediaError.unreadable }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = (properties?[kCGImagePropertyPixelWidth] as? Int) ?? 0
        let height = (properties?[kCGImagePropertyPixelHeight] as? Int) ?? 0
        guard width > 0, height > 0 else { throw FeedbackMediaError.unreadable }

        let side = min(FeedbackLimits.maxImageSide, max(width, height))
        guard let image = scaled(source, maxPixelSize: side) else { throw FeedbackMediaError.unreadable }

        var encoded: Data?
        for quality in qualities {
            guard let jpeg = jpegData(image, quality: quality) else { throw FeedbackMediaError.unreadable }
            encoded = jpeg
            if jpeg.count <= FeedbackLimits.maxImageBytes { break }
        }
        guard let jpeg = encoded, jpeg.count <= FeedbackLimits.maxImageBytes else {
            throw FeedbackMediaError.unreadable
        }
        let thumbnail = scaled(source, maxPixelSize: min(thumbnailSide, side)).flatMap { jpegData($0, quality: 0.7) }
        return FeedbackAttachment(kind: .image, payload: .data(jpeg), byteCount: jpeg.count,
                                  mimeType: "image/jpeg", fileExtension: "jpg", thumbnail: thumbnail)
    }

    static func prepareVideo(fileURL: URL, contentType: UTType) async throws -> FeedbackAttachment {
        let size = try fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= FeedbackLimits.maxVideoBytes else { throw FeedbackMediaError.videoTooLarge }
        let isMP4 = contentType.conforms(to: .mpeg4Movie)
        let asset = AVURLAsset(url: fileURL)
        let seconds = (try? await asset.load(.duration).seconds).flatMap { $0.isFinite ? $0 : nil }
        var thumbnail: Data?
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: thumbnailSide * 2, height: thumbnailSide * 2)
        if let poster = try? await generator.image(at: .zero).image {
            thumbnail = jpegData(poster, quality: 0.7)
        }
        return FeedbackAttachment(kind: .video, payload: .file(fileURL), byteCount: size,
                                  mimeType: isMP4 ? "video/mp4" : "video/quicktime",
                                  fileExtension: isMP4 ? "mp4" : "mov", thumbnail: thumbnail, duration: seconds)
    }

    private nonisolated static func scaled(_ source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Only the compression quality is written: nothing else is carried over from the source.
    private nonisolated static func jpegData(_ image: CGImage, quality: Double) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image,
                                   [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
