
import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class AppDependencies {
    static let shared: AppDependencies = {
        let persistence = PersistenceController()

        do {
            let storage = try LocalImageStorageService()
            let repository = ImageRepository(
                modelContext: persistence.container.mainContext,
                storageService: storage
            )
            return AppDependencies(
                persistenceController: persistence,
                imageStorageService: storage,
                imageRepository: repository
            )
        } catch {
            fatalError("Failed to initialize app dependencies: \(error)")
        }
    }()

    let persistenceController: PersistenceController
    let imageStorageService: any ImageStorageService
    let imageRepository: any ImageRepositoryProtocol
    private(set) var recoveryMessage: String?

    init(
        persistenceController: PersistenceController,
        imageStorageService: any ImageStorageService,
        imageRepository: any ImageRepositoryProtocol
    ) {
        self.persistenceController = persistenceController
        self.imageStorageService = imageStorageService
        self.imageRepository = imageRepository
    }

    func recoverPendingOperations() async {
        do {
            let failures = try await imageRepository.recoverPendingDeletions()
            guard !failures.isEmpty else { return }

            let details = failures
                .sorted { $0.key.uuidString < $1.key.uuidString }
                .map { "\($0.key): \($0.value.localizedDescription)" }
                .joined(separator: "\n")
            recoveryMessage = "Some vault items need recovery:\n\(details)"
        } catch is CancellationError {
            return
        } catch {
            recoveryMessage = "Could not check for interrupted vault operations: \(error.localizedDescription)"
        }
    }

    func dismissRecoveryMessage() {
        recoveryMessage = nil
    }
}
