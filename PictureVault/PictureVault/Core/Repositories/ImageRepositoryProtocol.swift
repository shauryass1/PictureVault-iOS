import Foundation

@MainActor
protocol ImageRepositoryProtocol {

    func importImage(
        _ request: ImageImportRequest
    ) async throws -> ImageImportResult

    func fetchAll() async throws -> [ArchivedImage]

    func fetchImage(
        id: UUID
    ) async throws -> ArchivedImage?

    func thumbnailURL(
        for imageID: UUID
    ) async throws -> URL?

    func originalURL(
        for imageID: UUID
    ) async throws -> URL

    func updateNotes(
        imageID: UUID,
        notes: String?
    ) async throws

    func deleteImage(
        id: UUID
    ) async throws

    func pendingRecoveryIDs() async throws -> [UUID]

    func recoverPendingDeletions() async throws
        -> [UUID: ImageRepositoryError]
}
