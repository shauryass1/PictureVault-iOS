import Foundation
import SwiftData
import Testing
@testable import PictureVault

@MainActor
private final class ImporterRepositorySpy: ImageRepositoryProtocol {
    var importResult: ImageImportResult
    private(set) var receivedRequest: ImageImportRequest?

    init(importResult: ImageImportResult) {
        self.importResult = importResult
    }

    func importImage(_ request: ImageImportRequest) async throws -> ImageImportResult {
        receivedRequest = request
        return importResult
    }

    func fetchAll() async throws -> [ArchivedImage] { [] }
    func fetchImage(id: UUID) async throws -> ArchivedImage? { nil }
    func thumbnailURL(for imageID: UUID) async throws -> URL? { nil }
    func originalURL(for imageID: UUID) async throws -> URL {
        throw ImageRepositoryError.imageNotFound
    }
    func updateNotes(imageID: UUID, notes: String?) async throws {}
    func deleteImage(id: UUID) async throws {}
    func pendingRecoveryIDs() async throws -> [UUID] { [] }
    func recoverPendingDeletions() async throws -> [UUID: ImageRepositoryError] { [:] }
}

@MainActor
struct ImageRepositoryVaultImporterTests {
    @Test func mapsPhotoRequestIntoCoreImportContract() async throws {
        let archivedImage = ArchivedImage(
            originalStorageKey: "Originals/photo.jpg",
            originalFileName: "photo.jpg",
            fileExtension: "jpg"
        )
        let repository = ImporterRepositorySpy(importResult: .imported(archivedImage))
        let importer = ImageRepositoryVaultImporter(repository: repository)
        let capturedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let request = PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/photo.jpg"),
            sourceIdentifier: "photos-library-id",
            originalFilename: "holiday.jpg",
            sourceType: "photos",
            capturedAt: capturedAt,
            location: PhotoLocation(latitude: 10.25, longitude: 20.5)
        )

        let outcome = try await importer.importPhoto(request)

        guard case .imported = outcome else {
            Issue.record("Expected imported outcome.")
            return
        }
        #expect(repository.receivedRequest?.sourceType == .photos)
        #expect(repository.receivedRequest?.sourceIdentifier == "photos-library-id")
        #expect(repository.receivedRequest?.originalFileName == "holiday.jpg")
        #expect(repository.receivedRequest?.capturedAt == capturedAt)
        #expect(repository.receivedRequest?.latitude == 10.25)
        #expect(repository.receivedRequest?.longitude == 20.5)
    }

    @Test func mapsDuplicateOutcomeWithoutReplacingRepositoryResult() async throws {
        let archivedImage = ArchivedImage(
            originalStorageKey: "Originals/photo.jpg",
            originalFileName: "photo.jpg",
            fileExtension: "jpg"
        )
        let repository = ImporterRepositorySpy(
            importResult: .alreadyPresent(archivedImage)
        )
        let importer = ImageRepositoryVaultImporter(repository: repository)

        let outcome = try await importer.importPhoto(
            PhotoImportRequest(
                sourceURL: URL(fileURLWithPath: "/tmp/photo.jpg"),
                sourceIdentifier: nil,
                originalFilename: "photo.jpg",
                sourceType: "camera",
                capturedAt: nil,
                location: nil
            )
        )

        guard case .alreadyPresent = outcome else {
            Issue.record("Expected already-present outcome.")
            return
        }
        #expect(repository.receivedRequest?.sourceType == .camera)
    }

    @Test func rejectsUnknownSourceType() async throws {
        let repository = ImporterRepositorySpy(
            importResult: .imported(
                ArchivedImage(
                    originalStorageKey: "Originals/photo.jpg",
                    originalFileName: "photo.jpg",
                    fileExtension: "jpg"
                )
            )
        )
        let importer = ImageRepositoryVaultImporter(repository: repository)

        do {
            _ = try await importer.importPhoto(
                PhotoImportRequest(
                    sourceURL: URL(fileURLWithPath: "/tmp/photo.jpg"),
                    sourceIdentifier: nil,
                    originalFilename: "photo.jpg",
                    sourceType: "unknown",
                    capturedAt: nil,
                    location: nil
                )
            )
            Issue.record("Expected unsupported-source error.")
        } catch VaultImportError.unsupportedSource("unknown") {
        }
        #expect(repository.receivedRequest == nil)
    }
}
