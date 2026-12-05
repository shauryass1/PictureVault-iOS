
import Foundation
import Observation

@Observable
@MainActor
final class AppDependencies {
    static let shared = AppDependencies()

    let persistenceController: PersistenceController

    private init() {
        persistenceController = PersistenceController()
    }
}
