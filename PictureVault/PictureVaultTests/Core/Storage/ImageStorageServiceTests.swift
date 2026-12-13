
import XCTest
import ImageIO
import UniformTypeIdentifiers

@testable import PictureVault

final class ImageStorageServiceTests: XCTestCase {

    private var temporaryDirectory: URL!
    private var sourceImageURL: URL!
    private var service: LocalImageStorageService!


    override func setUpWithError() throws {

        try super.setUpWithError()

        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "PictureVaultTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: temporaryDirectory,
            withIntermediateDirectories: true
        )

        sourceImageURL = temporaryDirectory
            .appendingPathComponent("fixture.png")

        try makeFixtureImage(at: sourceImageURL)

        service = try LocalImageStorageService(
            rootDirectory: temporaryDirectory
                .appendingPathComponent("Vault"),
            maximumThumbnailPixelSize: 128
        )
    }


    override func tearDownWithError() throws {

        try? FileManager.default.removeItem(
            at: temporaryDirectory
        )

        try super.tearDownWithError()
    }




    func testStoreOriginalPreservesBytes() async throws {

        let imageID = UUID()

        let originalBytes = try Data(
            contentsOf: sourceImageURL
        )

        let stored = try await service.storeOriginal(
            from: sourceImageURL,
            imageID: imageID
        )

        let storedURL = try service.url(
            for: stored.storageKey
        )

        let storedBytes = try Data(
            contentsOf: storedURL
        )

        XCTAssertEqual(
            originalBytes,
            storedBytes
        )

        XCTAssertEqual(
            stored.byteCount,
            Int64(originalBytes.count)
        )

        XCTAssertEqual(
            stored.storageKey,
            "Originals/\(imageID.uuidString).png"
        )
    }




    func testThumbnailGeneration() async throws {

        let imageID = UUID()

        let original = try await service.storeOriginal(
            from: sourceImageURL,
            imageID: imageID
        )

        let thumbnail = try await service.createThumbnail(
            for: original.storageKey,
            imageID: imageID
        )

        let thumbnailURL = try service.url(
            for: thumbnail.storageKey
        )

        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: thumbnailURL.path
            )
        )

        XCTAssertGreaterThan(
            thumbnail.byteCount,
            0
        )

        let source = CGImageSourceCreateWithURL(
            thumbnailURL as CFURL,
            nil
        )

        XCTAssertNotNil(source)

        XCTAssertEqual(
            CGImageSourceGetType(source!) as String?,
            UTType.jpeg.identifier
        )

        let properties = CGImageSourceCopyPropertiesAtIndex(
            source!,
            0,
            nil
        ) as? [CFString: Any]

        let width = properties?[
            kCGImagePropertyPixelWidth
        ] as? Int ?? 0

        let height = properties?[
            kCGImagePropertyPixelHeight
        ] as? Int ?? 0

        XCTAssertLessThanOrEqual(
            max(width, height),
            128
        )
    }

    func testThumbnailNormalizesExifOrientation() async throws {
        let orientedSourceURL = temporaryDirectory
            .appendingPathComponent("rotated.jpg")
        try makeOrientedFixtureImage(at: orientedSourceURL)

        let imageID = UUID()
        let original = try await service.storeOriginal(
            from: orientedSourceURL,
            imageID: imageID
        )
        let thumbnail = try await service.createThumbnail(
            for: original.storageKey,
            imageID: imageID
        )
        let thumbnailURL = try service.url(for: thumbnail.storageKey)
        let source = try XCTUnwrap(
            CGImageSourceCreateWithURL(thumbnailURL as CFURL, nil)
        )
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
            as? [CFString: Any]

        XCTAssertEqual(
            properties?[kCGImagePropertyPixelWidth] as? Int,
            24
        )
        XCTAssertEqual(
            properties?[kCGImagePropertyPixelHeight] as? Int,
            32
        )
    }




    func testInvalidStorageKeysAreRejected() {

        let invalidKeys = [
            "../outside.png",
            "/tmp/outside.png",
            "Originals/../../outside.png",
            "Other/\(UUID().uuidString).png",
            "Originals/not-a-uuid.png"
        ]

        for key in invalidKeys {

            XCTAssertThrowsError(
                try service.url(for: key),
                "Expected rejection for \(key)"
            )
        }
    }




    func testDeleteFiles() async throws {

        let imageID = UUID()

        let original = try await service.storeOriginal(
            from: sourceImageURL,
            imageID: imageID
        )

        let thumbnail = try await service.createThumbnail(
            for: original.storageKey,
            imageID: imageID
        )

        let originalURL = try service.url(
            for: original.storageKey
        )

        let thumbnailURL = try service.url(
            for: thumbnail.storageKey
        )

        try await service.deleteFiles(
            for: imageID
        )

        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: originalURL.path
            )
        )

        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: thumbnailURL.path
            )
        )


        try await service.deleteFiles(
            for: imageID
        )
    }




    func testMissingSourceThrows() async throws {

        let missingURL = temporaryDirectory
            .appendingPathComponent("missing.png")

        do {

            _ = try await service.storeOriginal(
                from: missingURL,
                imageID: UUID()
            )

            XCTFail("Expected sourceUnavailable")

        } catch let error as ImageStorageError {

            guard case .sourceUnavailable = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }




    func testInvalidImageThrows() async throws {

        let invalidURL = temporaryDirectory
            .appendingPathComponent("invalid.txt")

        try Data("Not an image".utf8).write(
            to: invalidURL
        )

        do {

            _ = try await service.storeOriginal(
                from: invalidURL,
                imageID: UUID()
            )

            XCTFail("Expected unsupportedImage")

        } catch let error as ImageStorageError {

            guard case .unsupportedImage = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }




    private func makeFixtureImage(at url: URL) throws {

        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: 32,
            height: 24,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo
                .premultipliedLast.rawValue
        ),
        let image = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {

            throw ImageStorageError.unsupportedImage
        }

        CGImageDestinationAddImage(
            destination,
            image,
            nil
        )

        guard CGImageDestinationFinalize(destination) else {
            throw ImageStorageError.unsupportedImage
        }
    }

    private func makeOrientedFixtureImage(at url: URL) throws {
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: 32,
            height: 24,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ),
        let image = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw ImageStorageError.unsupportedImage
        }

        CGImageDestinationAddImage(
            destination,
            image,
            [kCGImagePropertyOrientation: 6] as CFDictionary
        )

        guard CGImageDestinationFinalize(destination) else {
            throw ImageStorageError.unsupportedImage
        }
    }
}
