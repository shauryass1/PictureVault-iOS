import Foundation
import SwiftData

@MainActor
final class ImageRepository: ImageRepositoryProtocol {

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

        // Persist a cleanup intent before writing managed files.

        let image = ArchivedImage(
            id: imageID,
            originalStorageKey: "",
            originalFileName: request.originalFileName,
            fileExtension: "",
            contentType: metadata.contentType,
            pixelWidth: metadata.pixelWidth,
            pixelHeight: metadata.pixelHeight,
            capturedAt: request.capturedAt ?? metadata.capturedAt,
            sourceType: request.sourceType,
            sourceIdentifier: sourceIdentifier,
            contentSHA256: contentHash
        )

        image.latitude = metadata.latitude
        image.longitude = metadata.longitude
        image.vaultState = .pendingDeletion

        modelContext.insert(image)

        try saveChanges()

        // Store the original and its thumbnail.

        let original: StoredImageFile
        let thumbnail: StoredImageFile

        do {
            try Task.checkCancellation()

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

        // Finalize metadata only after both files are stored.

        image.originalStorageKey = original.storageKey
        image.thumbnailStorageKey = thumbnail.storageKey
        image.fileSizeBytes = original.byteCount

        image.fileExtension = URL(
            fileURLWithPath: original.storageKey
        ).pathExtension

        image.vaultState = .active

        do {
            try saveChanges()
        } catch {
            let persistenceError = error

            try await cleanupFailedImport(
                imageID: imageID
            )

            throw persistenceError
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

        try saveChanges()
    }

    // MARK: - Safe Deletion

    func deleteImage(
        id: UUID
    ) async throws {

        await importCoordinator.acquire()

        defer {
            importCoordinator.release()
        }

        try Task.checkCancellation()

        guard let image = try findImage(id: id) else {
            throw ImageRepositoryError.imageNotFound
        }

        // Persist the deletion intent before deleting files.

        if image.vaultState != .pendingDeletion {

            image.vaultState = .pendingDeletion

            try saveChanges()
        }

        // Complete deletion or leave a retryable record.

        try await finishPendingDeletion(
            imageID: id
        )
    }

    // MARK: - Error Recovery

    func pendingRecoveryIDs() async throws -> [UUID] {

        try fetchPendingDeletionIDs()
    }

    @discardableResult
    func recoverPendingDeletions()
        async throws -> [UUID: ImageRepositoryError] {

        await importCoordinator.acquire()

        defer {
            importCoordinator.release()
        }

        try Task.checkCancellation()

        let pendingIDs = try fetchPendingDeletionIDs()

        var failures: [UUID: ImageRepositoryError] = [:]

        for imageID in pendingIDs {

            try Task.checkCancellation()

            do {
                try await finishPendingDeletion(
                    imageID: imageID
                )

            } catch is CancellationError {
                throw CancellationError()

            } catch let error as ImageRepositoryError {
                failures[imageID] = error

            } catch {
                failures[imageID] =
                    ImageRepositoryError.inconsistentState(
                        recoveryID: imageID
                    )
            }
        }

        return failures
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

    private func saveChanges() throws {

        do {
            try modelContext.save()

        } catch {
            modelContext.rollback()

            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }
    }

    private func fetchPendingDeletionIDs()
        throws -> [UUID] {

        let descriptor = FetchDescriptor<ArchivedImage>()

        do {
            let images = try modelContext.fetch(descriptor)

            return images
                .filter {
                    $0.vaultState == .pendingDeletion
                }
                .map(\.id)

        } catch {
            throw ImageRepositoryError.persistenceFailed(
                underlying: error
            )
        }
    }

    private func finishPendingDeletion(
        imageID: UUID
    ) async throws {

        guard let image = try findImage(id: imageID) else {
            return
        }

        guard image.vaultState == .pendingDeletion else {
            throw ImageRepositoryError.inconsistentState(
                recoveryID: imageID
            )
        }

        // Remove managed files before deleting metadata.

        do {
            try await storageService.deleteFiles(
                for: imageID
            )

        } catch is CancellationError {
            throw CancellationError()

        } catch {
            throw ImageRepositoryError.storageFailed(
                underlying: error
            )
        }

        // Finalize the deletion in SwiftData.

        modelContext.delete(image)

        try saveChanges()
    }

    private func cleanupFailedImport(
        imageID: UUID
    ) async throws {

        do {
            try await finishPendingDeletion(
                imageID: imageID
            )

        } catch {
            throw ImageRepositoryError.inconsistentState(
                recoveryID: imageID
            )
        }
    }
}
