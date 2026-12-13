import Foundation
import SwiftData

@MainActor
final class PersistenceController {
    let container: ModelContainer

    init(inMemory: Bool = false, storeURL: URL? = nil) {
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
            container = try ModelContainer(
                for: schema,
                configurations: [configuration]
            )
        } catch {
            fatalError("Failed to initialize SwiftData: \(error)")
        }
    }
}
