import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import Remember

final class FeedbackMediaProcessorTests: XCTestCase {
    private func makeImage(width: Int, height: Int, type: UTType, withMetadata: Bool) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil))
        var properties: [CFString: Any] = [:]
        if withMetadata {
            properties[kCGImagePropertyGPSDictionary] = [kCGImagePropertyGPSLatitude: 52.2,
                                                         kCGImagePropertyGPSLatitudeRef: "N",
                                                         kCGImagePropertyGPSLongitude: 21.0,
                                                         kCGImagePropertyGPSLongitudeRef: "E"]
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifUserComment: "secret",
                                                          kCGImagePropertyExifLensMake: "Maker"]
            properties[kCGImagePropertyTIFFDictionary] = [kCGImagePropertyTIFFMake: "Camera Inc",
                                                          kCGImagePropertyTIFFModel: "X1"]
            properties[kCGImagePropertyOrientation] = 6
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    private func properties(_ data: Data) throws -> [CFString: Any] {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    func testLargeJPEGIsDownscaledAndMetadataStripped() throws {
        let input = try makeImage(width: 4000, height: 3000, type: .jpeg, withMetadata: true)
        XCTAssertNotNil(try properties(input)[kCGImagePropertyGPSDictionary], "the fixture carries GPS")
        let output = try FeedbackMediaProcessor.prepareImage(input)
        XCTAssertEqual(output.kind, .image)
        XCTAssertEqual(output.mimeType, "image/jpeg")
        XCTAssertEqual(output.fileExtension, "jpg")
        guard case .data(let data) = output.payload else { return XCTFail("images are in memory") }
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.jpeg.identifier)
        let result = try properties(data)
        let width = try XCTUnwrap(result[kCGImagePropertyPixelWidth] as? Int)
        let height = try XCTUnwrap(result[kCGImagePropertyPixelHeight] as? Int)
        XCTAssertEqual(max(width, height), 2048)
        XCTAssertEqual(width * 4, height * 3, accuracy: 8, "orientation 6 is baked in: landscape pixels come out portrait")
        XCTAssertNil(result[kCGImagePropertyGPSDictionary])
        let exif = result[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exif?[kCGImagePropertyExifUserComment])
        XCTAssertNil(exif?[kCGImagePropertyExifLensMake])
        let tiff = result[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        XCTAssertNil(tiff?[kCGImagePropertyTIFFMake])
        XCTAssertNil(tiff?[kCGImagePropertyTIFFModel])
        XCTAssertNotNil(output.thumbnail)
        XCTAssertLessThanOrEqual(output.byteCount, FeedbackLimits.maxImageBytes)
    }

    func testSmallImageIsNotUpscaledAndPNGBecomesJPEG() throws {
        let input = try makeImage(width: 100, height: 60, type: .png, withMetadata: false)
        let output = try FeedbackMediaProcessor.prepareImage(input)
        guard case .data(let data) = output.payload else { return XCTFail("images are in memory") }
        let result = try properties(data)
        XCTAssertEqual(result[kCGImagePropertyPixelWidth] as? Int, 100)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.jpeg.identifier)
    }

    func testUnreadableDataThrows() {
        XCTAssertThrowsError(try FeedbackMediaProcessor.prepareImage(Data("not an image".utf8))) {
            XCTAssertEqual($0 as? FeedbackMediaError, .unreadable)
        }
        XCTAssertThrowsError(try FeedbackMediaProcessor.prepareImage(Data())) {
            XCTAssertEqual($0 as? FeedbackMediaError, .unreadable)
        }
    }

    private func tempFile(bytes: Int, ext: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
        try Data(count: bytes).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testVideoSizeLimitIsFifteenMegabytesInclusive() async throws {
        let over = try tempFile(bytes: FeedbackLimits.maxVideoBytes + 1, ext: "mov")
        do {
            _ = try await FeedbackMediaProcessor.prepareVideo(fileURL: over, contentType: .quickTimeMovie)
            XCTFail("15 MB + 1 byte must be rejected")
        } catch {
            XCTAssertEqual(error as? FeedbackMediaError, .videoTooLarge)
        }
        let exact = try tempFile(bytes: FeedbackLimits.maxVideoBytes, ext: "mov")
        let video = try await FeedbackMediaProcessor.prepareVideo(fileURL: exact, contentType: .quickTimeMovie)
        XCTAssertEqual(video.byteCount, FeedbackLimits.maxVideoBytes)
    }

    func testVideoTypeMapsToMimeAndExtension() async throws {
        let mov = try await FeedbackMediaProcessor.prepareVideo(fileURL: tempFile(bytes: 10, ext: "mov"),
                                                                contentType: .quickTimeMovie)
        XCTAssertEqual(mov.mimeType, "video/quicktime")
        XCTAssertEqual(mov.fileExtension, "mov")
        let mp4 = try await FeedbackMediaProcessor.prepareVideo(fileURL: tempFile(bytes: 10, ext: "mp4"),
                                                                contentType: .mpeg4Movie)
        XCTAssertEqual(mp4.mimeType, "video/mp4")
        XCTAssertEqual(mp4.fileExtension, "mp4")
        XCTAssertEqual(mp4.kind, .video)
    }
}
