import Foundation
import Observation

@MainActor
@Observable
final class ImageDetailViewModel {
    private let imageID: UUID
    private let repository: any ImageRepositoryProtocol

    private(set) var image: ArchivedImage?
    private(set) var contentURL: URL?
    private(set) var isLoading = false
    private(set) var isDeleting = false
    private(set) var errorMessage: String?

    init(imageID: UUID, repository: any ImageRepositoryProtocol) {
        self.imageID = imageID
        self.repository = repository
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            guard let fetchedImage = try await repository.fetchImage(id: imageID) else {
                errorMessage = "This item is no longer in your vault."
                return
            }
            image = fetchedImage
            if let thumbnailURL = try await repository.thumbnailURL(for: imageID) {
                contentURL = thumbnailURL
            } else {
                contentURL = try await repository.originalURL(for: imageID)
            }
        } catch {
            errorMessage = "Could not open this image. \(error.localizedDescription)"
        }
    }

    func delete() async -> Bool {
        guard !isDeleting else { return false }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await repository.deleteImage(id: imageID)
            return true
        } catch {
            errorMessage = "Could not remove this vault copy. \(error.localizedDescription)"
            return false
        }
    }

    func clearError() {
        errorMessage = nil
    }
}
