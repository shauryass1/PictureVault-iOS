import Foundation
import SwiftData

@MainActor
final class ImageRepository {

    // MARK: - Dependencies

    private let modelContext: ModelContext
    private let storageService: any ImageStorageService
    private let importCoordinator = ImportCoordinator()

    // MARK: - Initialization

    init(
        modelContext: ModelContext,
        storageService: any ImageStorageService
    ) {
        self.modelContext = modelContext
        self.storageService = storageService
    }

    // MARK: - Import Image

    func importImage(
        _ request: ImageImportRequest
    ) async throws -> ImageImportResult {

        await importCoordinator.acquire()

        defer {
            importCoordinator.release()
        }

        try Task.checkCancellation()

        let stagedSource: StagedImportSource

        do {
            stagedSource = try await ImportSourceStager.stage(
                from: request.sourceURL
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch ImportSourceStagerError.invalidSource {
            throw ImageRepositoryError.invalidImportSource
        } catch {
            if !FileManager.default.isReadableFile(
                atPath: request.sourceURL.path
            ) {
                throw ImageRepositoryError.invalidImportSource
            }

            throw ImageRepositoryError.storageFailed(
                underlying: error
            )
        }

        defer {
            ImportSourceStager.cleanup(stagedSource)
        }

        try Task.checkCancellation()

        let metadata: ImageMetadata
        let contentHash: String

        do {
            metadata = try await ImageMetadataReader.read(
                from: stagedSource.fileURL
            )

            contentHash = try await FileHasher.sha256(
                for: stagedSource.fileURL
            )

        } catch is CancellationError {
            throw CancellationError()

        } catch is ImageMetadataReaderError {
            throw ImageRepositoryError.invalidImportSource

        } catch {
            throw ImageRepositoryError.storageFailed(
                underlying: error
            )
        }

        try Task.checkCancellation()

        let sourceIdentifier = normalizedSourceIdentifier(
            request.sourceIdentifier
        )

        if let existingImage = try findDuplicate(
            sourceType: request.sourceType,
            sourceIdentifier: sourceIdentifier,
            contentHash: contentHash
        ) {
            guard existingImage.vaultState == .active else {
                throw ImageRepositoryError.inconsistentState(
                    recoveryID: existingImage.id
                )
            }

            return .alreadyPresent(existingImage)
        }

        let imageID = UUID()

        let original: StoredImageFile
        let thumbnail: StoredImageFile

        do {
            original = try await storageService.storeOriginal(
                from: stagedSource.fileURL,
                imageID: imageID
            )

            try Task.checkCancellation()

            thumbnail = try await storageService.createThumbnail(
                for: original.storageKey,
                imageID: imageID
            )

            try Task.checkCancellation()

        } catch {
            let storageError = error

            try await cleanupFailedImport(
                imageID: imageID
            )

            if storageError is CancellationError {
                throw storageError
            }

            throw ImageRepositoryError.storageFailed(
                underlying: storageError
            )
        }

        let fileExtension = URL(
            fileURLWithPath: original.storageKey
        ).pathExtension

        let image = ArchivedImage(
            id: imageID,
            originalStorageKey: original.storageKey,
            thumbnailStorageKey: thumbnail.storageKey,
            originalFileName: request.originalFileName,
            fileExtension: fileExtension,
            contentType: metadata.contentType,
            fileSizeBytes: original.byteCount,
            pixelWidth: metadata.pixelWidth,
            pixelHeight: metadata.pixelHeight,
            capturedAt: request.capturedAt ?? metadata.capturedAt,
            sourceType: request.sourceType,
            sourceIdentifier: sourceIdentifier,
            contentSHA256: contentHash
        )

        image.latitude = metadata.latitude
        image.longitude = metadata.longitude

        modelContext.insert(image)

        do {
            try modelContext.save()
        } catch {
            let persistenceError = error

            modelContext.rollback()

            try await cleanupFailedImport(
                imageID: imageID
            )

            throw ImageRepositoryError.persistenceFailed(
                underlying: persistenceError
            )
        }

        return .imported(image)
    }

    // MARK: - Fetch Images

    func fetchAll() async throws -> [ArchivedImage] {

        let descriptor = FetchDescriptor<ArchivedImage>(
            sortBy: [
                SortDescriptor(
                    \ArchivedImage.importedAt,
                    order: .reverse
                )
            ]
        )

        do {
            let images = try modelContext.fetch(descriptor)

            return images.filter {
                $0.vaultState == .active
            }

        } catch {
            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }
    }

    func fetchImage(
        id: UUID
    ) async throws -> ArchivedImage? {

        guard let image = try findImage(id: id),
              image.vaultState == .active else {
            return nil
        }

        return image
    }

    // MARK: - Update Notes

    func updateNotes(
        imageID: UUID,
        notes: String?
    ) async throws {

        guard let image = try findImage(id: imageID),
              image.vaultState == .active else {
            throw ImageRepositoryError.imageNotFound
        }

        image.notes = notes

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()

            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }
    }

    // MARK: - Private Helpers

    private func findImage(
        id: UUID
    ) throws -> ArchivedImage? {

        var descriptor = FetchDescriptor<ArchivedImage>(
            predicate: #Predicate<ArchivedImage> { image in
                image.id == id
            }
        )

        descriptor.fetchLimit = 1

        do {
            return try modelContext.fetch(descriptor).first
        } catch {
            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }
    }

    private func normalizedSourceIdentifier(
        _ identifier: String?
    ) -> String? {

        guard let identifier,
              !identifier.trimmingCharacters(
                in: .whitespacesAndNewlines
              ).isEmpty else {
            return nil
        }

        return identifier
    }

    private func findDuplicate(
        sourceType: ImageSourceType,
        sourceIdentifier: String?,
        contentHash: String
    ) throws -> ArchivedImage? {

        let descriptor = FetchDescriptor<ArchivedImage>(
            sortBy: [
                SortDescriptor(
                    \ArchivedImage.importedAt,
                    order: .forward
                )
            ]
        )

        let images: [ArchivedImage]

        do {
            images = try modelContext.fetch(descriptor)
        } catch {
            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }

        // First check the source identity.

        if let sourceIdentifier,
           let existingImage = images.first(where: { image in
               image.sourceType == sourceType &&
               image.sourceIdentifier == sourceIdentifier
           }) {
            return existingImage
        }

        // Then check exact file content.

        return images.first { image in
            image.contentSHA256 == contentHash
        }
    }

    private func cleanupFailedImport(
        imageID: UUID
    ) async throws {

        do {
            try await storageService.deleteFiles(
                for: imageID
            )
        } catch {
            throw ImageRepositoryError.inconsistentState(
                recoveryID: imageID
            )
        }
    }
}
