
import Foundation
import Observation

@Observable
@MainActor
final class AppDependencies {
    static let shared = AppDependencies()

    let persistenceController: PersistenceController
    let imageStorageService: any ImageStorageService

    private init() {
        persistenceController = PersistenceController()

        do {
            imageStorageService = try LocalImageStorageService()
        } catch {
            fatalError("Failed to initialize image storage: \(error)")
        }
    }
}
