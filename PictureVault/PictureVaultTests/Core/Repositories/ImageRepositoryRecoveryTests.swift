import Foundation
import SwiftData
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Testing
@testable import PictureVault

// MARK: - Mock Errors

nonisolated enum RecoveryTestStorageError: Error {

    case simulatedDeletionFailure
    case simulatedThumbnailFailure
}

// MARK: - Mock Storage
@MainActor
private final class RecoveryTestStorage: ImageStorageService{

    private nonisolated let base: LocalImageStorageService

    private var shouldFailDeletion = false
    private var shouldFailThumbnail = false

    init(rootDirectory: URL) throws {

        base = try LocalImageStorageService(
            rootDirectory: rootDirectory
        )
    }

    func setDeletionFailure(_ enabled: Bool) {

        shouldFailDeletion = enabled
    }

    func setThumbnailFailure(_ enabled: Bool) {

        shouldFailThumbnail = enabled
    }

    func storeOriginal(
        from sourceURL: URL,
        imageID: UUID
    ) async throws -> StoredImageFile {

        try await base.storeOriginal(
            from: sourceURL,
            imageID: imageID
        )
    }

    func createThumbnail(
        for originalKey: String,
        imageID: UUID
    ) async throws -> StoredImageFile {

        if shouldFailThumbnail {
            throw RecoveryTestStorageError
                .simulatedThumbnailFailure
        }

        return try await base.createThumbnail(
            for: originalKey,
            imageID: imageID
        )
    }

    nonisolated func url(
        for storageKey: String
    ) throws -> URL {

        try base.url(for: storageKey)
    }

    func deleteFiles(
        for imageID: UUID
    ) async throws {

        if shouldFailDeletion {
            throw RecoveryTestStorageError
                .simulatedDeletionFailure
        }

        try await base.deleteFiles(
            for: imageID
        )
    }
}

// MARK: - Recovery Tests

@MainActor
struct ImageRepositoryRecoveryTests {

    // MARK: - Test Environment

    private func withEnvironment(
        _ body: (
            ImageRepository,
            ModelContext,
            RecoveryTestStorage,
            URL
        ) async throws -> Void
    ) async throws {

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "RecoveryTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        defer {
            try? FileManager.default.removeItem(
                at: directory
            )
        }

        let storageDirectory = directory
            .appendingPathComponent(
                "Vault",
                isDirectory: true
            )

        let controller = try PersistenceController(
            inMemory: true
        )

        let context = ModelContext(controller.container)

        context.autosaveEnabled = false

        let storage = try RecoveryTestStorage(
            rootDirectory: storageDirectory
        )

        let repository = ImageRepository(
            modelContext: context,
            storageService: storage
        )

        try await body(
            repository,
            context,
            storage,
            directory
        )
    }

    // MARK: - Fixture Helpers

    private func makeImageFixture(
        in directory: URL
    ) throws -> URL {

        let url = directory.appendingPathComponent(
            "source.png"
        )

        let context = try #require(
            CGContext(
                data: nil,
                width: 120,
                height: 90,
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
                width: 120,
                height: 90
            )
        )

        let image = try #require(
            context.makeImage()
        )

        let destination = try #require(
            CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        )

        CGImageDestinationAddImage(
            destination,
            image,
            nil
        )

        try #require(
            CGImageDestinationFinalize(destination)
        )

        return url
    }

    private func makeRequest(
        url: URL
    ) -> ImageImportRequest {

        ImageImportRequest(
            sourceURL: url,
            sourceType: .other,
            sourceIdentifier: nil,
            originalFileName: url.lastPathComponent,
            capturedAt: nil
        )
    }

    private func importFixture(
        repository: ImageRepository,
        directory: URL
    ) async throws -> ArchivedImage {

        let url = try makeImageFixture(
            in: directory
        )

        let request = makeRequest(url: url)

        let result = try await repository.importImage(
            request
        )

        switch result {
        case .imported(let image):
            return image

        case .alreadyPresent:
            throw CocoaError(.fileWriteFileExists)
        }
    }

    private func fetchAllRecords(
        context: ModelContext
    ) throws -> [ArchivedImage] {

        try context.fetch(
            FetchDescriptor<ArchivedImage>()
        )
    }

    // MARK: - Deletion Tests

    @Test
    func deleteImageRemovesFilesAndMetadata()
        async throws {

        try await withEnvironment {
            repository, context, storage, directory in

            let image = try await importFixture(
                repository: repository,
                directory: directory
            )

            let imageID = image.id

            let originalURL = try storage.url(
                for: image.originalStorageKey
            )

            let thumbnailKey = try #require(
                image.thumbnailStorageKey
            )

            let thumbnailURL = try storage.url(
                for: thumbnailKey
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: thumbnailURL.path
                )
            )

            try await repository.deleteImage(
                id: imageID
            )

            #expect(
                !FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            #expect(
                !FileManager.default.fileExists(
                    atPath: thumbnailURL.path
                )
            )

            let fetchedImage = try await repository.fetchImage(
                id: imageID
            )

            #expect(fetchedImage == nil)

            let verificationContext = ModelContext(
                context.container
            )

            let records = try fetchAllRecords(
                context: verificationContext
            )

            #expect(records.isEmpty)
        }
    }

    @Test
    func deleteImageDoesNotRemoveSourceFile()
        async throws {

        try await withEnvironment {
            repository, _, _, directory in

            let sourceURL = try makeImageFixture(
                in: directory
            )

            let originalData = try Data(
                contentsOf: sourceURL
            )

            let result = try await repository.importImage(
                makeRequest(url: sourceURL)
            )

            guard case .imported(let image) = result else {

                Issue.record(
                    "Expected a newly imported image."
                )

                return
            }

            try await repository.deleteImage(
                id: image.id
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: sourceURL.path
                )
            )

            let remainingData = try Data(
                contentsOf: sourceURL
            )

            #expect(remainingData == originalData)
        }
    }

    @Test
    func deleteMissingImageThrowsError()
        async throws {

        try await withEnvironment {
            repository, _, _, _ in

            do {
                try await repository.deleteImage(
                    id: UUID()
                )

                Issue.record(
                    "Expected imageNotFound error."
                )

            } catch ImageRepositoryError.imageNotFound {
                // Expected error.

            } catch {
                Issue.record(
                    "Unexpected error: \(error)"
                )
            }
        }
    }

    // MARK: - Failure and Retry Tests

    @Test
    func failedDeletionCanBeRetried()
        async throws {

        try await withEnvironment {
            repository, context, storage, directory in

            let image = try await importFixture(
                repository: repository,
                directory: directory
            )

            let imageID = image.id

            let originalURL = try storage.url(
                for: image.originalStorageKey
            )

            await storage.setDeletionFailure(true)

            do {
                try await repository.deleteImage(
                    id: imageID
                )

                Issue.record(
                    "Expected storageFailed error."
                )

            } catch ImageRepositoryError.storageFailed(
                underlying: _
            ) {
                // Expected error.

            } catch {
                Issue.record(
                    "Unexpected error: \(error)"
                )
            }

            let records = try fetchAllRecords(
                context: context
            )

            let pending = try #require(
                records.first
            )

            #expect(records.count == 1)

            #expect(
                pending.vaultState == .pendingDeletion
            )

            let visibleImages = try await repository.fetchAll()

            #expect(visibleImages.isEmpty)

            #expect(
                FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            await storage.setDeletionFailure(false)

            try await repository.deleteImage(
                id: imageID
            )

            let remaining = try fetchAllRecords(
                context: context
            )

            #expect(remaining.isEmpty)

            #expect(
                !FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )
        }
    }

    @Test
    func recoveryHandlesPendingDeletionFromNewContext()
        async throws {

        try await withEnvironment {
            repository, context, storage, directory in

            let image = try await importFixture(
                repository: repository,
                directory: directory
            )

            let imageID = image.id

            let originalURL = try storage.url(
                for: image.originalStorageKey
            )

            // Simulate an interrupted deletion.

            image.vaultState = .pendingDeletion

            try context.save()

            // Create a new context and repository.

            let recoveryContext = ModelContext(
                context.container
            )

            recoveryContext.autosaveEnabled = false

            let recoveryRepository = ImageRepository(
                modelContext: recoveryContext,
                storageService: storage
            )

            let pendingIDs = try await recoveryRepository
                .pendingRecoveryIDs()

            #expect(pendingIDs == [imageID])

            let failures = try await recoveryRepository
                .recoverPendingDeletions()

            #expect(failures.isEmpty)

            let remaining = try fetchAllRecords(
                context: recoveryContext
            )

            #expect(remaining.isEmpty)

            #expect(
                !FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            // Repeated recovery must be harmless.

            let repeatedFailures = try await recoveryRepository
                .recoverPendingDeletions()

            #expect(repeatedFailures.isEmpty)
        }
    }

    @Test
    func failedImportLeavesRecoverableRecord()
        async throws {

        try await withEnvironment {
            repository, context, storage, directory in

            let sourceURL = try makeImageFixture(
                in: directory
            )

            await storage.setThumbnailFailure(true)
            await storage.setDeletionFailure(true)

            var recoveryID: UUID?

            do {
                _ = try await repository.importImage(
                    makeRequest(url: sourceURL)
                )

                Issue.record(
                    "Expected inconsistentState error."
                )

            } catch ImageRepositoryError.inconsistentState(
                recoveryID: let id
            ) {
                recoveryID = id

            } catch {
                Issue.record(
                    "Unexpected error: \(error)"
                )
            }

            let imageID = try #require(recoveryID)

            let records = try fetchAllRecords(
                context: context
            )

            let pending = try #require(
                records.first
            )

            #expect(records.count == 1)
            #expect(pending.id == imageID)

            #expect(
                pending.vaultState == .pendingImport
            )
            #expect(
                try context.fetch(FetchDescriptor<DeletedImageTombstone>()).isEmpty
            )

            let visibleImages = try await repository.fetchAll()

            #expect(visibleImages.isEmpty)

            let originalURL = try storage.url(
                for: "Originals/\(imageID.uuidString).png"
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            // Recovery must report the remaining failure.

            let failedRecovery = try await repository
                .recoverPendingDeletions()

            #expect(failedRecovery[imageID] != nil)

            // Remove simulated failures and retry.

            await storage.setDeletionFailure(false)
            await storage.setThumbnailFailure(false)

            let recoveryResult = try await repository
                .recoverPendingDeletions()

            #expect(recoveryResult.isEmpty)

            let remaining = try fetchAllRecords(
                context: context
            )

            #expect(remaining.isEmpty)

            #expect(
                !FileManager.default.fileExists(
                    atPath: originalURL.path
                )
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: sourceURL.path
                )
            )

            // Verify that importing again is possible.

            let retryResult = try await repository.importImage(
                makeRequest(url: sourceURL)
            )

            guard case .imported = retryResult else {

                Issue.record(
                    "Expected import after successful recovery."
                )

                return
            }

            let activeImages = try await repository.fetchAll()

            #expect(activeImages.count == 1)
        }
    }
}
