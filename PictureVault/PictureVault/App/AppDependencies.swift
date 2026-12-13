
import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class AppDependencies {
    static let shared = AppDependencies()

    let persistenceController: PersistenceController
    let imageStorageService: any ImageStorageService
    let imageRepository: any ImageRepositoryProtocol

    private init() {
        let persistence = PersistenceController()
        let storage: LocalImageStorageService

        do {
            storage = try LocalImageStorageService()
        } catch {
            fatalError("Failed to initialize image storage: \(error)")
        }

        persistenceController = persistence
        imageStorageService = storage
        imageRepository = ImageRepository(
            modelContext: persistence.container.mainContext,
            storageService: storage
        )
    }
}
