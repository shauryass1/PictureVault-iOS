import Foundation
import SwiftData
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Testing
@testable import PictureVault

nonisolated private enum AdvancedPersistenceError: Error {
    case simulatedSaveFailure
}

@MainActor
private final class SaveFault {
    var failAt: Int?
    private(set) var calls = 0

    func save(_ context: ModelContext) throws {
        calls += 1
        if calls == failAt {
            throw AdvancedPersistenceError.simulatedSaveFailure
        }
        try context.save()
    }
}

@MainActor
struct ImageRepositoryAdvancedTests {
    // MARK: - Test Environment

    private func withDirectory(
        _ body: @MainActor (URL) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AdvancedRepository-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        try await body(directory)
    }

    private func makeContext(storeURL: URL? = nil) throws -> ModelContext {
        let schema = Schema([
            ArchivedImage.self,
            Tag.self,
            ImageTag.self,
            DeletedImageTombstone.self
        ])
        let configuration: ModelConfiguration
        if let storeURL {
            configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func withEnvironment(
        _ body: @MainActor (ImageRepository, ModelContext, AdvancedTestStorage, SaveFault, URL) async throws -> Void
    ) async throws {
        try await withDirectory { directory in
            let context = try makeContext()
            let storage = try AdvancedTestStorage(rootDirectory: directory.appendingPathComponent("Vault"))
            let fault = SaveFault()
            let repository = ImageRepository(modelContext: context, storageService: storage, saveContext: { try fault.save($0) })
            try await body(repository, context, storage, fault, directory)
        }
    }

    private func fixture(in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent("source.png")
        let context = try #require(CGContext(data: nil, width: 120, height: 90,
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 120, height: 90))
        let image = try #require(context.makeImage())
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL,
            UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
        return url
    }

    private func request(
        _ url: URL,
        source: ImageSourceType = .other,
        sourceIdentifier: String? = nil
    ) -> ImageImportRequest {
        ImageImportRequest(sourceURL: url, sourceType: source, sourceIdentifier: sourceIdentifier,
            originalFileName: url.lastPathComponent, capturedAt: nil)
    }

    private func imported(_ repository: ImageRepository, _ url: URL) async throws -> ArchivedImage {
        let result = try await repository.importImage(request(url))
        guard case .imported(let image) = result else {
            Issue.record("Expected a new image.")
            throw CocoaError(.fileWriteFileExists)
        }
        return image
    }

    private func records(_ context: ModelContext) throws -> [ArchivedImage] {
        try context.fetch(FetchDescriptor<ArchivedImage>())
    }

    private func managedFiles(_ directory: URL) throws -> [URL] {
        let root = directory.appendingPathComponent("Vault")
        return try ["Originals", "Thumbnails"].flatMap { name in
            try FileManager.default.contentsOfDirectory(at: root.appendingPathComponent(name), includingPropertiesForKeys: nil)
        }
    }

    @Test func addingTombstoneModelPreservesExistingRecords() async throws {
        try await withDirectory { directory in
            let storeURL = directory.appendingPathComponent("Vault.store")
            let imageID: UUID
            do {
                let legacySchema = Schema([ArchivedImage.self, Tag.self, ImageTag.self])
                let configuration = ModelConfiguration(
                    schema: legacySchema,
                    url: storeURL,
                    cloudKitDatabase: .none
                )
                let container = try ModelContainer(
                    for: legacySchema,
                    configurations: [configuration]
                )
                let context = ModelContext(container)
                let image = ArchivedImage(
                    originalStorageKey: "Originals/legacy.png",
                    originalFileName: "legacy.png",
                    fileExtension: "png"
                )
                context.insert(image)
                try context.save()
                imageID = image.id
            }

            let upgradedContext = try makeContext(storeURL: storeURL)
            #expect(try records(upgradedContext).map(\.id) == [imageID])
            #expect(
                try upgradedContext.fetch(
                    FetchDescriptor<DeletedImageTombstone>()
                ).isEmpty
            )
        }
    }

    // MARK: - Invalid Inputs and Storage Failures

    @Test func invalidSourceDoesNotCreateRecordsOrFiles() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = directory.appendingPathComponent("invalid.jpg")
            try Data("Not an image".utf8).write(to: url)
            do {
                _ = try await repository.importImage(request(url))
                Issue.record("Expected invalidImportSource.")
            } catch ImageRepositoryError.invalidImportSource {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
            #expect(storage.storeCalls == 0)
        }
    }

    @Test func originalWriteFailureCleansUpIntent() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = try fixture(in: directory)
            storage.failOriginal = true
            do {
                _ = try await repository.importImage(request(url))
                Issue.record("Expected storageFailed.")
            } catch ImageRepositoryError.storageFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
            #expect(storage.deleteCalls == 1)
        }
    }

    @Test func thumbnailFailureCleansUpOriginal() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = try fixture(in: directory)
            storage.failThumbnail = true
            do {
                _ = try await repository.importImage(request(url))
                Issue.record("Expected storageFailed.")
            } catch ImageRepositoryError.storageFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    // MARK: - Persistence Failure Injection

    @Test func initialSaveFailurePreventsStorageWrites() async throws {
        try await withEnvironment { repository, context, storage, fault, directory in
            let url = try fixture(in: directory)
            fault.failAt = 1
            do {
                _ = try await repository.importImage(request(url))
                Issue.record("Expected persistenceFailed.")
            } catch ImageRepositoryError.persistenceFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(storage.storeCalls == 0)
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
        }
    }

    @Test func finalImportSaveFailureRemovesFilesAndIntent() async throws {
        try await withEnvironment { repository, context, storage, fault, directory in
            let url = try fixture(in: directory)
            fault.failAt = 2
            do {
                _ = try await repository.importImage(request(url))
                Issue.record("Expected persistenceFailed.")
            } catch ImageRepositoryError.persistenceFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(storage.storeCalls == 1)
            #expect(storage.deleteCalls == 1)
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
            #expect(fault.calls == 3)
        }
    }

    @Test func deletionIntentSaveFailureKeepsActiveImageAndFiles() async throws {
        try await withEnvironment { repository, context, storage, fault, directory in
            let image = try await imported(repository, fixture(in: directory))
            let id = image.id
            fault.failAt = fault.calls + 1
            do {
                try await repository.deleteImage(id: id)
                Issue.record("Expected persistenceFailed.")
            } catch ImageRepositoryError.persistenceFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(storage.deleteCalls == 0)
            #expect(try records(context).first?.vaultState == .active)
            #expect(try managedFiles(directory).count == 2)
        }
    }

    @Test func finalDeletionSaveFailureLeavesRetryableIntent() async throws {
        try await withEnvironment { repository, context, storage, fault, directory in
            let image = try await imported(repository, fixture(in: directory))
            let id = image.id
            fault.failAt = fault.calls + 2
            do {
                try await repository.deleteImage(id: id)
                Issue.record("Expected persistenceFailed.")
            } catch ImageRepositoryError.persistenceFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(try records(context).first?.vaultState == .pendingDeletion)
            #expect(try managedFiles(directory).isEmpty)
            #expect(try await repository.pendingRecoveryIDs() == [id])
            #expect(try await repository.recoverPendingDeletions().isEmpty)
            #expect(try records(context).isEmpty)
        }
    }

    @Test func failedNotesSaveRollsBack() async throws {
        try await withEnvironment { repository, _, _, fault, directory in
            let image = try await imported(repository, fixture(in: directory))
            let id = image.id
            try await repository.updateNotes(imageID: id, notes: "Old note")
            fault.failAt = fault.calls + 1
            do {
                try await repository.updateNotes(imageID: id, notes: "New note")
                Issue.record("Expected persistenceFailed.")
            } catch ImageRepositoryError.persistenceFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            let fetched = try await repository.fetchImage(id: id)
            #expect(fetched?.notes == "Old note")
        }
    }

    // MARK: - Partial Failure and Cancellation

    @Test func partialDeletionCanBeRecovered() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let image = try await imported(repository, fixture(in: directory))
            let id = image.id
            let originalURL = try storage.url(for: image.originalStorageKey)
            let thumbnailKey = try #require(image.thumbnailStorageKey)
            let thumbnailURL = try storage.url(for: thumbnailKey)
            storage.failAfterDeletingOriginal = true
            do {
                try await repository.deleteImage(id: id)
                Issue.record("Expected storageFailed.")
            } catch ImageRepositoryError.storageFailed(underlying: _) {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(!FileManager.default.fileExists(atPath: originalURL.path))
            #expect(FileManager.default.fileExists(atPath: thumbnailURL.path))
            #expect(try records(context).first?.vaultState == .pendingDeletion)
            storage.failAfterDeletingOriginal = false
            #expect(try await repository.recoverPendingDeletions().isEmpty)
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
        }
    }

    @Test func cancelledImportCleansUpAndReleasesCoordinator() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = try fixture(in: directory)
            let input = request(url)
            storage.cancelAfterOriginal = true
            let task = Task { @MainActor in
                _ = try await repository.importImage(input)
            }
            do {
                try await task.value
                Issue.record("Expected CancellationError.")
            } catch is CancellationError {
            } catch { Issue.record("Unexpected error: \(error)") }
            #expect(storage.storeCalls == 1)
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
            storage.cancelAfterOriginal = false
            _ = try await imported(repository, url)
            #expect(try records(context).count == 1)
        }
    }

    @Test func importAndDeleteOverlapHonorsDeletionTombstone() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = try fixture(in: directory)
            let old = try await imported(repository, url)
            let oldID = old.id
            let input = request(url)
            // Launch import while delete is inside its storage await.
            var importTask: Task<Void, Error>?
            storage.beforeDelete = {
                await withCheckedContinuation { (started: CheckedContinuation<Void, Never>) in
                    importTask = Task { @MainActor in
                        started.resume()
                        _ = try await repository.importImage(input)
                    }
                }
            }
            defer { storage.beforeDelete = nil }
            do {
                try await repository.deleteImage(id: oldID)
            } catch {
                importTask?.cancel()
                if let importTask { _ = await importTask.result }
                throw error
            }
            let task = try #require(importTask)
            do {
                _ = try await task.value
                Issue.record("Expected previouslyDeleted.")
            } catch ImageRepositoryError.previouslyDeleted {
            } catch {
                Issue.record("Unexpected error: \(error)")
            }
            #expect(try records(context).isEmpty)
            #expect(try managedFiles(directory).isEmpty)
        }
    }

    // MARK: - Disk Recovery

    @Test func pendingDeletionSurvivesContainerReopen() async throws {
        try await withDirectory { directory in
            let storeURL = directory.appendingPathComponent("Vault.store")
            let root = directory.appendingPathComponent("Vault")
            let url = try fixture(in: directory)
            let imageID: UUID
            do {
                let context = try makeContext(storeURL: storeURL)
                let storage = try AdvancedTestStorage(rootDirectory: root)
                let repository = ImageRepository(modelContext: context, storageService: storage)
                let result = try await repository.importImage(
                    request(url, source: .photos, sourceIdentifier: "photo-42")
                )
                guard case .imported(let image) = result else {
                    Issue.record("Expected a new import.")
                    return
                }
                imageID = image.id
                storage.failAfterDeletingOriginal = true
                do {
                    try await repository.deleteImage(id: imageID)
                    Issue.record("Expected storageFailed.")
                } catch ImageRepositoryError.storageFailed(underlying: _) {
                } catch { Issue.record("Unexpected error: \(error)") }
                #expect(try repositoryRecordIsPending(context, imageID))
            }
            // Reopen the same on-disk store with a fresh container and storage.
            let context = try makeContext(storeURL: storeURL)
            let storage = try LocalImageStorageService(rootDirectory: root)
            let repository = ImageRepository(modelContext: context, storageService: storage)
            #expect(try await repository.pendingRecoveryIDs() == [imageID])
            #expect(try await repository.recoverPendingDeletions().isEmpty)
            #expect(try records(context).isEmpty)
            let tombstones = try context.fetch(FetchDescriptor<DeletedImageTombstone>())
            #expect(tombstones.count == 1)
            #expect(tombstones.first?.sourceIdentifier == "photo-42")
            do {
                _ = try await repository.importImage(
                    request(url, source: .photos, sourceIdentifier: "photo-42")
                )
                Issue.record("Expected previouslyDeleted.")
            } catch ImageRepositoryError.previouslyDeleted {
            } catch {
                Issue.record("Unexpected error: \(error)")
            }
            #expect(try managedFiles(directory).isEmpty)
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    private func repositoryRecordIsPending(_ context: ModelContext, _ id: UUID) throws -> Bool {
        try records(context).contains { $0.id == id && $0.vaultState == .pendingDeletion }
    }

    // MARK: - User Data and CRUD

    @Test func duplicatePreservesTagsAndGeneratedContent() async throws {
        try await withEnvironment { repository, context, storage, _, directory in
            let url = try fixture(in: directory)
            let image = try await imported(repository, url)
            let id = image.id
            let tag = try Tag(name: "Receipt")
            let removedTag = try Tag(name: "AI suggestion")
            context.insert(tag)
            context.insert(removedTag)
            image.assignTag(tag, origin: .user)
            image.assignTag(removedTag, origin: .ai)
            image.removeTagAsUser(removedTag)
            image.notes = "Keep this"
            image.aiDescription = "Existing description"
            image.extractedText = "Existing OCR"
            image.analysisStatus = .completed
            try context.save()
            let result = try await repository.importImage(request(url, source: .drive))
            guard case .alreadyPresent(let existing) = result else {
                Issue.record("Expected duplicate.")
                return
            }
            #expect(existing.id == id)
            #expect(existing.notes == "Keep this")
            #expect(existing.aiDescription == "Existing description")
            #expect(existing.extractedText == "Existing OCR")
            #expect(existing.analysisStatus == .completed)
            #expect(existing.tags.map(\.id) == [tag.id])
            #expect(existing.imageTags.contains { $0.tag?.id == removedTag.id && $0.removedByUser })
            #expect(storage.storeCalls == 1)
            #expect(try records(context).count == 1)
        }
    }

    @Test func fetchAllSortsNewestFirst() async throws {
        try await withEnvironment { repository, context, _, _, _ in
            let older = ArchivedImage(originalStorageKey: "old.jpg", originalFileName: "old.jpg", fileExtension: "jpg", importedAt: Date(timeIntervalSince1970: 100))
            let newer = ArchivedImage(originalStorageKey: "new.jpg", originalFileName: "new.jpg", fileExtension: "jpg", importedAt: Date(timeIntervalSince1970: 200))
            context.insert(older)
            context.insert(newer)
            try context.save()
            let images = try await repository.fetchAll()
            #expect(images.map(\.id) == [newer.id, older.id])
        }
    }

    @Test func nilNotesClearsPersistedValue() async throws {
        try await withEnvironment { repository, context, _, _, directory in
            let image = try await imported(repository, fixture(in: directory))
            let id = image.id
            try await repository.updateNotes(imageID: id, notes: "Remove me")
            try await repository.updateNotes(imageID: id, notes: nil)
            let verification = ModelContext(context.container)
            let saved = try #require(records(verification).first)
            #expect(saved.id == id)
            #expect(saved.notes == nil)
        }
    }

    @Test func updateMissingImageThrows() async throws {
        try await withEnvironment { repository, _, _, _, _ in
            do {
                try await repository.updateNotes(imageID: UUID(), notes: "Missing")
                Issue.record("Expected imageNotFound.")
            } catch ImageRepositoryError.imageNotFound {
            } catch { Issue.record("Unexpected error: \(error)") }
        }
    }
    
    @Test
    func originalURLResolvesImportedImage() async throws {

        try await withEnvironment {
            repository, _, _, _, directory in

            let source = try fixture(in: directory)

            let image = try await imported(
                repository,
                source
            )

            let url = try await repository.originalURL(
                for: image.id
            )

            #expect(
                FileManager.default.fileExists(
                    atPath: url.path
                )
            )

            #expect(url != source)

            #expect(
                url.deletingLastPathComponent()
                    .lastPathComponent == "Originals"
            )

            let originalBytes = try Data(contentsOf: url)
            let sourceBytes = try Data(contentsOf: source)

            #expect(originalBytes == sourceBytes)
        }
    }
    
    @Test
    func thumbnailURLResolvesImportedImage() async throws {

        try await withEnvironment {
            repository, _, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            let resolvedURL = try await repository.thumbnailURL(
                for: image.id
            )

            let url = try #require(resolvedURL)

            #expect(
                FileManager.default.fileExists(
                    atPath: url.path
                )
            )

            #expect(
                url.deletingLastPathComponent()
                    .lastPathComponent == "Thumbnails"
            )
        }
    }
    
    @Test
    func missingThumbnailReturnsNil() async throws {

        try await withEnvironment {
            repository, _, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            let resolvedURL = try await repository.thumbnailURL(
                for: image.id
            )

            let url = try #require(resolvedURL)

            try FileManager.default.removeItem(at: url)

            let result = try await repository.thumbnailURL(
                for: image.id
            )

            #expect(result == nil)

            let existingImage = try await repository.fetchImage(
                id: image.id
            )

            #expect(existingImage != nil)
        }
    }
    
    @Test
    func nilThumbnailKeyReturnsNil() async throws {

        try await withEnvironment {
            repository, context, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            image.thumbnailStorageKey = nil

            try context.save()

            let result = try await repository.thumbnailURL(
                for: image.id
            )

            #expect(result == nil)
        }
    }
    @Test
    func missingOriginalThrowsStorageError() async throws {

        try await withEnvironment {
            repository, _, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            let url = try await repository.originalURL(
                for: image.id
            )

            try FileManager.default.removeItem(at: url)

            do {
                _ = try await repository.originalURL(
                    for: image.id
                )

                Issue.record("Expected storage failure.")

            } catch ImageRepositoryError.storageFailed(
                let underlying
            ) {

                guard let storageError =
                    underlying as? ImageStorageError else {

                    Issue.record("Unexpected underlying error.")
                    return
                }

                guard case .fileNotFound = storageError else {
                    Issue.record("Expected fileNotFound.")
                    return
                }

            } catch {
                Issue.record("Unexpected error: \(error)")
            }
        }
    }
    @Test
    func contentLookupForUnknownIDThrows() async throws {

        try await withEnvironment {
            repository, _, _, _, _ in

            let unknownID = UUID()

            do {
                _ = try await repository.originalURL(
                    for: unknownID
                )

                Issue.record("Expected imageNotFound.")

            } catch ImageRepositoryError.imageNotFound {
                // Expected result.
            } catch {
                Issue.record("Unexpected error: \(error)")
            }

            do {
                _ = try await repository.thumbnailURL(
                    for: unknownID
                )

                Issue.record("Expected imageNotFound.")

            } catch ImageRepositoryError.imageNotFound {
                // Expected result.
            } catch {
                Issue.record("Unexpected error: \(error)")
            }
        }
    }
    @Test(arguments: [
        VaultState.pendingImport,
        VaultState.pendingDeletion
    ])
    func inactiveImageContentIsUnavailable(
        state: VaultState
    ) async throws {

        try await withEnvironment {
            repository, context, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            image.vaultState = state

            try context.save()

            let fetched = try await repository.fetchImage(
                id: image.id
            )

            #expect(fetched == nil)

            let images = try await repository.fetchAll()

            #expect(!images.contains { $0.id == image.id })

            do {
                _ = try await repository.originalURL(
                    for: image.id
                )

                Issue.record("Expected imageNotFound.")

            } catch ImageRepositoryError.imageNotFound {
                // Expected result.
            } catch {
                Issue.record("Unexpected error: \(error)")
            }

            do {
                _ = try await repository.thumbnailURL(
                    for: image.id
                )

                Issue.record("Expected imageNotFound.")

            } catch ImageRepositoryError.imageNotFound {
                // Expected result.
            } catch {
                Issue.record("Unexpected error: \(error)")
            }
        }
    }
    @Test
    func invalidOriginalStorageKeyThrows() async throws {

        try await withEnvironment {
            repository, context, _, _, directory in

            let image = try await imported(
                repository,
                fixture(in: directory)
            )

            image.originalStorageKey = "../invalid.jpg"

            try context.save()

            do {
                _ = try await repository.originalURL(
                    for: image.id
                )

                Issue.record("Expected invalid storage key.")

            } catch ImageRepositoryError.storageFailed(
                let underlying
            ) {

                guard let storageError =
                    underlying as? ImageStorageError else {

                    Issue.record("Unexpected storage error.")
                    return
                }

                guard case .invalidStorageKey = storageError else {
                    Issue.record("Expected invalidStorageKey.")
                    return
                }

            } catch {
                Issue.record("Unexpected error: \(error)")
            }
        }
    }
    @Test
    func fetchAllUsesStableTieBreaker() async throws {

        try await withEnvironment {
            repository, context, _, _, _ in

            let date = Date(
                timeIntervalSince1970: 100
            )

            let firstID = try #require(
                UUID(uuidString:
                    "00000000-0000-0000-0000-000000000001"
                )
            )

            let secondID = try #require(
                UUID(uuidString:
                    "00000000-0000-0000-0000-000000000002"
                )
            )

            let first = ArchivedImage(
                id: firstID,
                originalStorageKey: "Originals/\(firstID).jpg",
                originalFileName: "first.jpg",
                fileExtension: "jpg",
                importedAt: date
            )

            let second = ArchivedImage(
                id: secondID,
                originalStorageKey: "Originals/\(secondID).jpg",
                originalFileName: "second.jpg",
                fileExtension: "jpg",
                importedAt: date
            )

            context.insert(second)
            context.insert(first)

            try context.save()

            let images = try await repository.fetchAll()

            #expect(
                images.map(\.id) == [firstID, secondID]
            )
        }
    }
}
