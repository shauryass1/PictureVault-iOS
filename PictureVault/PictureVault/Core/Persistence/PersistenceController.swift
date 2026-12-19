import Foundation
import SwiftData
import os

enum PersistenceError: LocalizedError {
    case containerCreationFailed(underlying: Error)

    var errorDescription: String? { "PictureVault could not open its local vault." }
}

@MainActor
final class PersistenceController {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "PictureVault",
        category: "Persistence"
    )

    let container: ModelContainer

    init(
        inMemory: Bool = false,
        storeURL: URL? = nil,
        makeContainer: (Schema, ModelConfiguration) throws -> ModelContainer = { schema, configuration in
            try ModelContainer(for: schema, configurations: [configuration])
        }
    ) throws {
        let schema = Schema([
            ArchivedImage.self,
            Tag.self,
            ImageTag.self,
            DeletedImageTombstone.self
        ])
        let configuration: ModelConfiguration
        if let storeURL {
            configuration = ModelConfiguration(schema: schema, url: storeURL)
        } else {
            configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory
            )
        }

        do {
            container = try makeContainer(schema, configuration)
        } catch {
            Self.logger.fault(
                "Could not create ModelContainer: \(error.localizedDescription, privacy: .public)"
            )
            throw PersistenceError.containerCreationFailed(underlying: error)
        }
    }
}
