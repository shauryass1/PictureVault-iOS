import Foundation
import SwiftData
import Testing
@testable import PictureVault

nonisolated private enum VaultViewModelTestError: Error {
    case fetchFailed
    case deleteFailed
}

@MainActor
private final class VaultViewModelRepository: ImageRepositoryProtocol {
    var images: [ArchivedImage] = []
    var shouldFailFetch = false
    var shouldFailDelete = false
    var shouldFailThumbnail = false
    var contentURL: URL?
    private(set) var deletedIDs: [UUID] = []

    func importImage(_ request: ImageImportRequest) async throws -> ImageImportResult {
        throw VaultViewModelTestError.fetchFailed
    }

    func fetchAll() async throws -> [ArchivedImage] {
        if shouldFailFetch { throw VaultViewModelTestError.fetchFailed }
        return images
    }

    func fetchImage(id: UUID) async throws -> ArchivedImage? {
        images.first { $0.id == id }
    }

    func thumbnailURL(for imageID: UUID) async throws -> URL? {
        if shouldFailThumbnail { throw VaultViewModelTestError.fetchFailed }
        return contentURL
    }

    func originalURL(for imageID: UUID) async throws -> URL {
        guard let contentURL else { throw ImageRepositoryError.imageNotFound }
        return contentURL
    }

    func updateNotes(imageID: UUID, notes: String?) async throws {}

    func deleteImage(id: UUID) async throws {
        if shouldFailDelete { throw VaultViewModelTestError.deleteFailed }
        deletedIDs.append(id)
        images.removeAll { $0.id == id }
    }

    func pendingRecoveryIDs() async throws -> [UUID] { [] }

    func recoverPendingDeletions() async throws -> [UUID: ImageRepositoryError] { [:] }
}

@MainActor
struct VaultViewModelTests {
    private func image(name: String = "image.jpg") -> ArchivedImage {
        ArchivedImage(
            originalStorageKey: "Originals/\(name)",
            originalFileName: name,
            fileExtension: "jpg",
            contentType: "image/jpeg",
            fileSizeBytes: 123,
            pixelWidth: 40,
            pixelHeight: 30,
            sourceType: .photos
        )
    }

    @Test func galleryLoadsRepositoryImages() async throws {
        let expected = [image(name: "newest.jpg"), image(name: "older.jpg")]
        let repository = VaultViewModelRepository()
        repository.images = expected
        let viewModel = GalleryViewModel(repository: repository)

        await viewModel.load()

        #expect(viewModel.images.map(\.id) == expected.map(\.id))
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func gallerySurfacesFetchFailureAndCanRetry() async throws {
        let repository = VaultViewModelRepository()
        repository.shouldFailFetch = true
        let viewModel = GalleryViewModel(repository: repository)

        await viewModel.load()

        #expect(viewModel.images.isEmpty)
        #expect(viewModel.errorMessage != nil)
        repository.shouldFailFetch = false
        await viewModel.load()
        #expect(viewModel.errorMessage == nil)
    }

    @Test func imageDetailLoadsMetadataAndPreviewURL() async throws {
        let archivedImage = image()
        let previewURL = URL(fileURLWithPath: "/tmp/preview.jpg")
        let repository = VaultViewModelRepository()
        repository.images = [archivedImage]
        repository.contentURL = previewURL
        let viewModel = ImageDetailViewModel(
            imageID: archivedImage.id,
            repository: repository
        )

        await viewModel.load()

        #expect(viewModel.image?.id == archivedImage.id)
        #expect(viewModel.contentURL == previewURL)
        #expect(viewModel.loadErrorMessage == nil)
    }

    @Test func imageDetailSurfacesPreviewFailureSeparatelyFromDeleteFailure() async throws {
        let archivedImage = image()
        let repository = VaultViewModelRepository()
        repository.images = [archivedImage]
        repository.shouldFailThumbnail = true
        let viewModel = ImageDetailViewModel(
            imageID: archivedImage.id,
            repository: repository
        )

        await viewModel.load()

        #expect(viewModel.image?.id == archivedImage.id)
        #expect(viewModel.loadErrorMessage != nil)
        #expect(viewModel.deleteErrorMessage == nil)
    }

    @Test func imageDetailDeleteFailureKeepsItemAndReportsError() async throws {
        let archivedImage = image()
        let repository = VaultViewModelRepository()
        repository.images = [archivedImage]
        repository.shouldFailDelete = true
        let viewModel = ImageDetailViewModel(
            imageID: archivedImage.id,
            repository: repository
        )
        await viewModel.load()

        let deleted = await viewModel.delete()

        #expect(!deleted)
        #expect(repository.images.contains { $0.id == archivedImage.id })
        #expect(viewModel.deleteErrorMessage != nil)
    }

    @Test func imageDetailDeleteSuccessCallsRepository() async throws {
        let archivedImage = image()
        let repository = VaultViewModelRepository()
        repository.images = [archivedImage]
        let viewModel = ImageDetailViewModel(
            imageID: archivedImage.id,
            repository: repository
        )

        let deleted = await viewModel.delete()

        #expect(deleted)
        #expect(repository.deletedIDs == [archivedImage.id])
    }
}
