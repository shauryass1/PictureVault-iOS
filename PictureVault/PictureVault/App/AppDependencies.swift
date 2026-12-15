import Foundation
import Observation
import SwiftData
import os

@Observable
@MainActor
final class AppDependencies {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "PictureVault",
        category: "AppDependencies"
    )

    static func make() throws -> AppDependencies {
        do {
            let persistence = try PersistenceController()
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
            Self.logger.fault(
                "Could not create app dependencies: \(error.localizedDescription, privacy: .public)"
            )
            throw error
        }
    }
    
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
