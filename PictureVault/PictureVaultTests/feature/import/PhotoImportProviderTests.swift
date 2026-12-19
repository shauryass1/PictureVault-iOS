
import XCTest
import UniformTypeIdentifiers
@testable import PictureVault

final class PhotosImportProviderTests: XCTestCase {

    func testImportedPhotoFileStoresURL() {

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("test.jpg")

        let importedFile = ImportedPhotoFile(
            url: url,
            originalFilename: "test.jpg"
        )

        XCTAssertEqual(importedFile.url, url)
    }

    func testPhotoImportSourceStoresMetadata() {

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("photo.jpg")

        let source = PhotoImportSource(
            url: url,
            originalFilename: "photo.jpg",
            sourceIdentifier: "photo-123"
        )

        XCTAssertEqual(source.originalFilename, "photo.jpg")
        XCTAssertEqual(source.sourceIdentifier, "photo-123")
        XCTAssertEqual(source.fileExtension, "jpg")
    }

    func testPhotoImportSourceCleanup() async throws {

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        try Data([0x01, 0x02]).write(to: url)

        let source = PhotoImportSource(
            url: url,
            originalFilename: "test.jpg",
            sourceIdentifier: nil
        )

        try await source.cleanup()

        XCTAssertFalse(
            FileManager.default.fileExists(atPath: url.path)
        )
    }
}
