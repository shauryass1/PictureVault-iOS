import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Testing
@testable import PictureVault

@MainActor
struct ImageMetadataReaderTests {

    // MARK: - Test Helpers

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "ImageMetadataReaderTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        return directory
    }

    private func makeImage(
        width: Int,
        height: Int
    ) throws -> CGImage {

        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        )

        context.setFillColor(
            red: 0.2,
            green: 0.4,
            blue: 0.8,
            alpha: 1.0
        )

        context.fill(
            CGRect(
                x: 0,
                y: 0,
                width: CGFloat(width),
                height: CGFloat(height)
            )
        )

        return try #require(context.makeImage())
    }

    private func makeImageFile(
        named name: String,
        type: UTType,
        width: Int = 120,
        height: Int = 90,
        properties: [String: Any] = [:],
        in directory: URL
    ) throws -> URL {

        let fileURL = directory.appendingPathComponent(name)

        let image = try makeImage(
            width: width,
            height: height
        )

        let destination = try #require(
            CGImageDestinationCreateWithURL(
                fileURL as CFURL,
                type.identifier as CFString,
                1,
                nil
            )
        )

        CGImageDestinationAddImage(
            destination,
            image,
            properties as CFDictionary
        )

        try #require(
            CGImageDestinationFinalize(destination)
        )

        return fileURL
    }

    // MARK: - Dimensions Tests

    @Test
    func readsPNGDimensions() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = try makeImageFile(
            named: "test.png",
            type: .png,
            width: 120,
            height: 90,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        #expect(metadata.pixelWidth == 120)
        #expect(metadata.pixelHeight == 90)
    }

    @Test
    func readsJPEGDimensions() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = try makeImageFile(
            named: "test.jpg",
            type: .jpeg,
            width: 240,
            height: 160,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        #expect(metadata.pixelWidth == 240)
        #expect(metadata.pixelHeight == 160)
    }

    // MARK: - Content Type Tests

    @Test
    func detectsContentType() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let pngURL = try makeImageFile(
            named: "image.png",
            type: .png,
            in: directory
        )

        let jpegURL = try makeImageFile(
            named: "image.jpg",
            type: .jpeg,
            in: directory
        )

        let pngMetadata = try await ImageMetadataReader.read(
            from: pngURL
        )

        let jpegMetadata = try await ImageMetadataReader.read(
            from: jpegURL
        )

        #expect(pngMetadata.contentType == UTType.png.identifier)
        #expect(jpegMetadata.contentType == UTType.jpeg.identifier)

        #expect(
            pngMetadata.preferredFileExtension ==
            UTType.png.preferredFilenameExtension
        )

        #expect(
            jpegMetadata.preferredFileExtension ==
            UTType.jpeg.preferredFilenameExtension
        )
    }

    @Test
    func detectsTypeDespiteWrongExtension() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let originalURL = try makeImageFile(
            named: "original.jpg",
            type: .jpeg,
            in: directory
        )

        let renamedURL = directory
            .appendingPathComponent("renamed.png")

        try FileManager.default.moveItem(
            at: originalURL,
            to: renamedURL
        )

        let metadata = try await ImageMetadataReader.read(
            from: renamedURL
        )

        #expect(renamedURL.pathExtension == "png")
        #expect(metadata.contentType == UTType.jpeg.identifier)

        #expect(
            metadata.preferredFileExtension ==
            UTType.jpeg.preferredFilenameExtension
        )
    }

    // MARK: - Capture Date Tests

    @Test
    func readsCaptureDate() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let properties: [String: Any] = [
            kCGImagePropertyExifDictionary as String: [
                kCGImagePropertyExifDateTimeOriginal as String:
                    "2026:12:01 10:30:00",
                "OffsetTimeOriginal": "+01:00"
            ]
        ]

        let fileURL = try makeImageFile(
            named: "dated.jpg",
            type: .jpeg,
            properties: properties,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        let expectedDate = try #require(
            ISO8601DateFormatter().date(
                from: "2026-12-01T09:30:00Z"
            )
        )

        let capturedAt = try #require(metadata.capturedAt)

        #expect(capturedAt == expectedDate)
    }

    @Test
    func captureDateWithoutOffsetReturnsNil() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let properties: [String: Any] = [
            kCGImagePropertyExifDictionary as String: [
                kCGImagePropertyExifDateTimeOriginal as String:
                    "2026:12:01 10:30:00"
            ]
        ]

        let fileURL = try makeImageFile(
            named: "no-offset.jpg",
            type: .jpeg,
            properties: properties,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        #expect(metadata.capturedAt == nil)
    }

    // MARK: - GPS Tests

    @Test
    func readsGPSLocation() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let properties: [String: Any] = [
            kCGImagePropertyGPSDictionary as String: [
                kCGImagePropertyGPSLatitude as String: 33.5,
                kCGImagePropertyGPSLatitudeRef as String: "S",
                kCGImagePropertyGPSLongitude as String: 70.25,
                kCGImagePropertyGPSLongitudeRef as String: "W"
            ]
        ]

        let fileURL = try makeImageFile(
            named: "location.jpg",
            type: .jpeg,
            properties: properties,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        let latitude = try #require(metadata.latitude)
        let longitude = try #require(metadata.longitude)

        #expect(abs(latitude - (-33.5)) < 0.000001)
        #expect(abs(longitude - (-70.25)) < 0.000001)
    }

    // MARK: - Optional Metadata Tests

    @Test
    func handlesMissingOptionalMetadata() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = try makeImageFile(
            named: "no-metadata.png",
            type: .png,
            in: directory
        )

        let metadata = try await ImageMetadataReader.read(
            from: fileURL
        )

        #expect(metadata.pixelWidth == 120)
        #expect(metadata.pixelHeight == 90)
        #expect(metadata.capturedAt == nil)
        #expect(metadata.latitude == nil)
        #expect(metadata.longitude == nil)
    }

    // MARK: - Error Tests

    @Test
    func invalidImageThrowsError() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = directory
            .appendingPathComponent("invalid.jpg")

        try Data("Not an image".utf8).write(to: fileURL)

        do {
            _ = try await ImageMetadataReader.read(
                from: fileURL
            )

            Issue.record("Expected unsupportedImage error.")

        } catch ImageMetadataReaderError.unsupportedImage {
            // Expected error.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test
    func missingFileThrowsError() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let missingURL = directory
            .appendingPathComponent("missing.jpg")

        do {
            _ = try await ImageMetadataReader.read(
                from: missingURL
            )

            Issue.record("Expected sourceUnavailable error.")

        } catch ImageMetadataReaderError.sourceUnavailable {
            // Expected error.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test
    func nonFileURLThrowsError() async throws {
        let url = try #require(
            URL(string: "https://example.com/image.jpg")
        )

        do {
            _ = try await ImageMetadataReader.read(
                from: url
            )

            Issue.record("Expected invalidFileURL error.")

        } catch ImageMetadataReaderError.invalidFileURL {
            // Expected error.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}
