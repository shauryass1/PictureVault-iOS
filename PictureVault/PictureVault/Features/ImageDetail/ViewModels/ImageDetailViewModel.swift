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
    private(set) var loadErrorMessage: String?
    private(set) var deleteErrorMessage: String?

    init(imageID: UUID, repository: any ImageRepositoryProtocol) {
        self.imageID = imageID
        self.repository = repository
    }

    func load() async {
        isLoading = true
        loadErrorMessage = nil
        image = nil
        contentURL = nil
        defer { isLoading = false }

        do {
            guard let fetchedImage = try await repository.fetchImage(id: imageID) else {
                loadErrorMessage = "This item is no longer in your vault."
                return
            }
            image = fetchedImage
            if let thumbnailURL = try await repository.thumbnailURL(for: imageID) {
                contentURL = thumbnailURL
            } else {
                contentURL = try await repository.originalURL(for: imageID)
            }
        } catch {
            loadErrorMessage = "Could not open this image. \(error.localizedDescription)"
        }
    }

    func delete() async -> Bool {
        guard !isDeleting else { return false }
        isDeleting = true
        deleteErrorMessage = nil
        defer { isDeleting = false }

        do {
            try await repository.deleteImage(id: imageID)
            return true
        } catch {
            deleteErrorMessage = "Could not remove this vault copy. \(error.localizedDescription)"
            return false
        }
    }

    func clearDeleteError() {
        deleteErrorMessage = nil
    }
}
