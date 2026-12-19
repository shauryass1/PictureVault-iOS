import Foundation
import Testing
@testable import PictureVault

private enum StartupRecoveryTestError: Error {
    case unexpectedCall
    case recoveryCheckFailed
}

@MainActor
private final class StartupRecoveryRepository: ImageRepositoryProtocol {
    var recoveryFailures: [UUID: ImageRepositoryError] = [:]
    var recoveryError: Error?
    private(set) var recoveryCalls = 0
    
    func thumbnailURL(
        for imageID: UUID
    ) async throws -> URL? {

        throw StartupRecoveryTestError.unexpectedCall
    }

    func originalURL(
        for imageID: UUID
    ) async throws -> URL {

        throw StartupRecoveryTestError.unexpectedCall
    }

    func importImage(_ request: ImageImportRequest) async throws -> ImageImportResult {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func fetchAll() async throws -> [ArchivedImage] {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func fetchImage(id: UUID) async throws -> ArchivedImage? {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func updateNotes(imageID: UUID, notes: String?) async throws {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func deleteImage(id: UUID) async throws {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func pendingRecoveryIDs() async throws -> [UUID] {
        throw StartupRecoveryTestError.unexpectedCall
    }

    func recoverPendingDeletions() async throws -> [UUID: ImageRepositoryError] {
        recoveryCalls += 1
        if let recoveryError {
            throw recoveryError
        }
        return recoveryFailures
    }
}

@MainActor
struct AppStartupRecoveryTests {
    private func makeDependencies(
        repository: StartupRecoveryRepository,
        directory: URL
    ) throws -> AppDependencies {
        let storage = try LocalImageStorageService(
            rootDirectory: directory.appendingPathComponent("Vault")
        )
        return AppDependencies(
            persistenceController: try PersistenceController(inMemory: true),
            imageStorageService: storage,
            imageRepository: repository
        )
    }

    @Test func startupRecoveryRunsAndReportsPerItemFailures() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StartupRecovery-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: directory) }

        let imageID = UUID()
        let repository = StartupRecoveryRepository()
        repository.recoveryFailures[imageID] = .storageFailed(
            underlying: StartupRecoveryTestError.recoveryCheckFailed
        )
        let dependencies = try makeDependencies(
            repository: repository,
            directory: directory
        )

        await dependencies.recoverPendingOperations()

        #expect(repository.recoveryCalls == 1)
        #expect(dependencies.recoveryMessage?.contains(imageID.uuidString) == true)
        #expect(dependencies.recoveryMessage?.contains("Storage failed") == true)

        dependencies.dismissRecoveryMessage()
        #expect(dependencies.recoveryMessage == nil)
    }

    @Test func startupRecoveryDoesNotReportWhenAllOperationsRecover() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StartupRecovery-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: directory) }

        let repository = StartupRecoveryRepository()
        let dependencies = try makeDependencies(
            repository: repository,
            directory: directory
        )

        await dependencies.recoverPendingOperations()

        #expect(repository.recoveryCalls == 1)
        #expect(dependencies.recoveryMessage == nil)
    }

    @Test func startupRecoveryReportsRepositoryCheckErrors() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StartupRecovery-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: directory) }

        let repository = StartupRecoveryRepository()
        repository.recoveryError = StartupRecoveryTestError.recoveryCheckFailed
        let dependencies = try makeDependencies(
            repository: repository,
            directory: directory
        )

        await dependencies.recoverPendingOperations()

        #expect(repository.recoveryCalls == 1)
        #expect(dependencies.recoveryMessage?.contains("Could not check") == true)
    }
}
