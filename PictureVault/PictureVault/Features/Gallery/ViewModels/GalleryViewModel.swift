import Foundation
import Observation

@MainActor
@Observable
final class GalleryViewModel {
    private let repository: any ImageRepositoryProtocol

    private(set) var images: [ArchivedImage] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    init(repository: any ImageRepositoryProtocol) {
        self.repository = repository
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            images = try await repository.fetchAll()
        } catch {
            errorMessage = "Could not load your vault. \(error.localizedDescription)"
        }
    }
}
