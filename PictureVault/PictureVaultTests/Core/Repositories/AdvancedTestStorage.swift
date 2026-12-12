import Foundation
@testable import PictureVault

nonisolated enum AdvancedStorageError: Error {
    case originalWriteFailed
    case thumbnailWriteFailed
    case partialDeletionFailed
}

// Match the MainActor-isolated protocol in the current project.
@MainActor
final class AdvancedTestStorage: ImageStorageService {
    private nonisolated let base: LocalImageStorageService
    private var originalKeys: [UUID: String] = [:]

    var failOriginal = false
    var failThumbnail = false
    var failAfterDeletingOriginal = false
    var cancelAfterOriginal = false
    var beforeDelete: (@MainActor () async -> Void)?
    private(set) var storeCalls = 0
    private(set) var deleteCalls = 0

    init(rootDirectory: URL) throws {
        base = try LocalImageStorageService(rootDirectory: rootDirectory)
    }

    func storeOriginal(from sourceURL: URL, imageID: UUID) async throws -> StoredImageFile {
        storeCalls += 1
        if failOriginal { throw AdvancedStorageError.originalWriteFailed }
        let file = try await base.storeOriginal(from: sourceURL, imageID: imageID)
        originalKeys[imageID] = file.storageKey
        if cancelAfterOriginal {
            // Cancel the import task itself, not the test runner.
            withUnsafeCurrentTask { task in task?.cancel() }
        }
        return file
    }

    func createThumbnail(for originalKey: String, imageID: UUID) async throws -> StoredImageFile {
        if failThumbnail { throw AdvancedStorageError.thumbnailWriteFailed }
        return try await base.createThumbnail(for: originalKey, imageID: imageID)
    }

    nonisolated func url(for storageKey: String) throws -> URL {
        try base.url(for: storageKey)
    }

    func deleteFiles(for imageID: UUID) async throws {
        deleteCalls += 1
        if let beforeDelete {
            self.beforeDelete = nil
            await beforeDelete()
        }
        if failAfterDeletingOriginal {
            if let key = originalKeys[imageID] {
                let originalURL = try base.url(for: key)
                if FileManager.default.fileExists(atPath: originalURL.path) {
                    try FileManager.default.removeItem(at: originalURL)
                }
            }
            throw AdvancedStorageError.partialDeletionFailed
        }
        try await base.deleteFiles(for: imageID)
        originalKeys.removeValue(forKey: imageID)
    }
}
