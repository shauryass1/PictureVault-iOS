import Foundation
import SwiftData

@MainActor
final class ImageRepository: ImageRepositoryProtocol {

    // MARK: - Dependencies

    private let modelContext: ModelContext
    private let storageService: any ImageStorageService
    private let importCoordinator = ImportCoordinator()
    private let saveContext: @MainActor (ModelContext) throws -> Void

    // MARK: - Initialization

    init(
        modelContext: ModelContext,
        storageService: any ImageStorageService,
        saveContext: @escaping @MainActor (ModelContext) throws -> Void = { context in
            try context.save()
        }
    ) {
        self.modelContext = modelContext
        self.storageService = storageService
        self.saveContext = saveContext
    }

    // MARK: - Import Image

    func importImage(_ request: ImageImportRequest) async throws -> ImageImportResult {
        await importCoordinator.acquire()
        defer { importCoordinator.release() }
        try Task.checkCancellation()

        let stagedSource: StagedImportSource
        do {
            stagedSource = try await ImportSourceStager.stage(from: request.sourceURL)
        } catch is CancellationError {
            throw CancellationError()
        } catch ImportSourceStagerError.invalidSource {
            throw ImageRepositoryError.invalidImportSource
        } catch {
            if !FileManager.default.isReadableFile(atPath: request.sourceURL.path) {
                throw ImageRepositoryError.invalidImportSource
            }
            throw ImageRepositoryError.storageFailed(underlying: error)
        }
        defer { ImportSourceStager.cleanup(stagedSource) }
        try Task.checkCancellation()

        let metadata: ImageMetadata
        let contentHash: String
        do {
            metadata = try await ImageMetadataReader.read(from: stagedSource.fileURL)
            contentHash = try await FileHasher.sha256(for: stagedSource.fileURL)
        } catch is CancellationError {
            throw CancellationError()
        } catch is ImageMetadataReaderError {
            throw ImageRepositoryError.invalidImportSource
        } catch {
            throw ImageRepositoryError.storageFailed(underlying: error)
        }
        try Task.checkCancellation()

        let sourceIdentifier = normalizedSourceIdentifier(request.sourceIdentifier)
        if let existingImage = try findDuplicate(
            sourceType: request.sourceType,
            sourceIdentifier: sourceIdentifier,
            contentHash: contentHash
        ) {
            guard existingImage.vaultState == .active else {
                throw ImageRepositoryError.inconsistentState(recoveryID: existingImage.id)
            }
            return .alreadyPresent(existingImage)
        }
        if try matchesDeletionTombstone(
            sourceType: request.sourceType,
            sourceIdentifier: sourceIdentifier,
            contentHash: contentHash
        ) {
            throw ImageRepositoryError.previouslyDeleted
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
        image.latitude = request.latitude ?? metadata.latitude
        image.longitude = request.longitude ?? metadata.longitude
        image.vaultState = .pendingImport
        modelContext.insert(image)
        try saveChanges()

        let original: StoredImageFile
        let thumbnail: StoredImageFile
        do {
            try Task.checkCancellation()
            original = try await storageService.storeOriginal(
                from: stagedSource.fileURL, imageID: imageID
            )
            try Task.checkCancellation()
            thumbnail = try await storageService.createThumbnail(
                for: original.storageKey, imageID: imageID
            )
            try Task.checkCancellation()
        } catch {
            let storageError = error
            try await cleanupFailedImport(imageID: imageID)
            if storageError is CancellationError { throw storageError }
            throw ImageRepositoryError.storageFailed(underlying: storageError)
        }

        image.originalStorageKey = original.storageKey
        image.thumbnailStorageKey = thumbnail.storageKey
        image.fileSizeBytes = original.byteCount
        image.fileExtension = URL(fileURLWithPath: original.storageKey).pathExtension
        image.vaultState = .active
        do {
            try saveChanges()
        } catch {
            let persistenceError = error
            try await cleanupFailedImport(imageID: imageID)
            throw persistenceError
        }
        return .imported(image)
    }

    // MARK: - Fetch Images

    func fetchAll() async throws -> [ArchivedImage] {
        let descriptor = FetchDescriptor<ArchivedImage>()

            do {
                return try modelContext.fetch(descriptor)
                    .filter { $0.vaultState == .active }
                    .sorted { first, second in

                        if first.importedAt != second.importedAt {
                            return first.importedAt > second.importedAt
                        }

                        return first.id.uuidString < second.id.uuidString
                    }

            } catch {
                throw ImageRepositoryError.persistenceFailed(
                    underlying: error
                )
            }
    }

    func fetchImage(id: UUID) async throws -> ArchivedImage? {
        guard let image = try findImage(id: id), image.vaultState == .active else {
            return nil
        }
        return image
    }
    
    // MARK: - Image Content

    func thumbnailURL(
        for imageID: UUID
    ) async throws -> URL? {

        guard let image = try findImage(id: imageID),
              image.vaultState == .active else {
            throw ImageRepositoryError.imageNotFound
        }

        guard let storageKey = image.thumbnailStorageKey else {
            return nil
        }

        let url = try resolveStorageURL(for: storageKey)

        let exists = await Task.detached {
            FileManager.default.fileExists(atPath: url.path)
        }.value

        return exists ? url : nil
    }

    func originalURL(
        for imageID: UUID
    ) async throws -> URL {

        guard let image = try findImage(id: imageID),
              image.vaultState == .active else {
            throw ImageRepositoryError.imageNotFound
        }

        let url = try resolveStorageURL(
            for: image.originalStorageKey
        )

        let exists = await Task.detached {
            FileManager.default.fileExists(atPath: url.path)
        }.value

        guard exists else {
            throw ImageRepositoryError.storageFailed(
                underlying: ImageStorageError.fileNotFound
            )
        }

        return url
    }


    // MARK: - Update Notes

    func updateNotes(imageID: UUID, notes: String?) async throws {
        guard let image = try findImage(id: imageID), image.vaultState == .active else {
            throw ImageRepositoryError.imageNotFound
        }
        image.notes = notes
        try saveChanges()
    }

    // MARK: - Safe Deletion

    func deleteImage(id: UUID) async throws {
        await importCoordinator.acquire()
        defer { importCoordinator.release() }
        try Task.checkCancellation()
        guard let image = try findImage(id: id) else {
            throw ImageRepositoryError.imageNotFound
        }
        // Persist the deletion intent before deleting files.
        if image.vaultState != .pendingDeletion {
            image.vaultState = .pendingDeletion
            try saveChanges()
        }
        try await finishPendingDeletion(imageID: id)
    }

    // MARK: - Error Recovery

    func pendingRecoveryIDs() async throws -> [UUID] {
        try fetchPendingDeletionIDs()
    }

    @discardableResult
    func recoverPendingDeletions() async throws -> [UUID: ImageRepositoryError] {
        await importCoordinator.acquire()
        defer { importCoordinator.release() }
        try Task.checkCancellation()
        let pendingIDs = try fetchPendingDeletionIDs()
        var failures: [UUID: ImageRepositoryError] = [:]
        for imageID in pendingIDs {
            try Task.checkCancellation()
            do {
                try await finishPendingDeletion(imageID: imageID)
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as ImageRepositoryError {
                failures[imageID] = error
            } catch {
                failures[imageID] = .inconsistentState(recoveryID: imageID)
            }
        }
        return failures
    }

    // MARK: - Private Helpers
    private func resolveStorageURL(
        for storageKey: String
    ) throws -> URL {

        do {
            return try storageService.url(
                for: storageKey
            )
        } catch {
            throw ImageRepositoryError.storageFailed(
                underlying: error
            )
        }
    }

    private func findImage(id: UUID) throws -> ArchivedImage? {
        var descriptor = FetchDescriptor<ArchivedImage>(
            predicate: #Predicate<ArchivedImage> { image in image.id == id }
        )
        descriptor.fetchLimit = 1
        do {
            return try modelContext.fetch(descriptor).first
        } catch {
            throw ImageRepositoryError.persistenceFailed(underlying: error)
        }
    }

    private func normalizedSourceIdentifier(_ identifier: String?) -> String? {
        guard let identifier,
              !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return identifier.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matchesDeletionTombstone(
        sourceType: ImageSourceType,
        sourceIdentifier: String?,
        contentHash: String
    ) throws -> Bool {
        do {
            let tombstones = try modelContext.fetch(
                FetchDescriptor<DeletedImageTombstone>()
            )
            if let sourceIdentifier {
                return tombstones.contains {
                    $0.sourceType == sourceType &&
                    $0.sourceIdentifier == sourceIdentifier
                }
            }
            return tombstones.contains { $0.contentSHA256 == contentHash }
        } catch {
            throw ImageRepositoryError.persistenceFailed(underlying: error)
        }
    }

    private func findDuplicate(
        sourceType: ImageSourceType,
        sourceIdentifier: String?,
        contentHash: String
    ) throws -> ArchivedImage? {
        let descriptor = FetchDescriptor<ArchivedImage>(sortBy: [
            SortDescriptor(\ArchivedImage.importedAt, order: .forward)
        ])
        let images: [ArchivedImage]
        do {
            images = try modelContext.fetch(descriptor)
        } catch {
            throw ImageRepositoryError.persistenceFailed(underlying: error)
        }
        // First check the source identity.
        if let sourceIdentifier,
           let existingImage = images.first(where: { image in
               image.sourceType == sourceType && image.sourceIdentifier == sourceIdentifier
           }) {
            return existingImage
        }
        // Then check exact file content.
        return images.first { $0.contentSHA256 == contentHash }
    }

    private func saveChanges() throws {
        do {
            try saveContext(modelContext)
        } catch {
            modelContext.rollback()
            throw ImageRepositoryError.persistenceFailed(underlying: error)
        }
    }

    private func fetchPendingDeletionIDs() throws -> [UUID] {
        do {
            return try modelContext.fetch(FetchDescriptor<ArchivedImage>())
                .filter {
                    $0.vaultState == .pendingImport ||
                    $0.vaultState == .pendingDeletion
                }
                .map(\.id)
        } catch {
            throw ImageRepositoryError.persistenceFailed(underlying: error)
        }
    }

    private func finishPendingDeletion(imageID: UUID) async throws {
        guard let image = try findImage(id: imageID) else { return }
        guard image.vaultState == .pendingImport ||
              image.vaultState == .pendingDeletion else {
            throw ImageRepositoryError.inconsistentState(recoveryID: imageID)
        }
        let shouldCreateTombstone = image.vaultState == .pendingDeletion
        do {
            try await storageService.deleteFiles(for: imageID)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ImageRepositoryError.storageFailed(underlying: error)
        }
        if shouldCreateTombstone {
            modelContext.insert(
                DeletedImageTombstone(
                    sourceType: image.sourceType,
                    sourceIdentifier: image.sourceIdentifier,
                    contentSHA256: image.contentSHA256
                )
            )
        }
        modelContext.delete(image)
        try saveChanges()
    }

    private func cleanupFailedImport(imageID: UUID) async throws {
        do {
            try await finishPendingDeletion(imageID: imageID)
        } catch {
            throw ImageRepositoryError.inconsistentState(recoveryID: imageID)
        }
    }
}
