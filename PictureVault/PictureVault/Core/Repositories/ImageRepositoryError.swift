import Foundation

enum ImageRepositoryError: Error, LocalizedError {

    case invalidImportSource
    case imageNotFound
    case persistenceFailed(underlying: Error)
    case storageFailed(underlying: Error)
    case inconsistentState(recoveryID: UUID)

    var errorDescription: String? {
        switch self {
        case .invalidImportSource:
            return "Invalid import source."

        case .imageNotFound:
            return "Archived image not found."

        case .persistenceFailed(let error):
            return "Persistence failed: \(error.localizedDescription)"

        case .storageFailed(let error):
            return "Storage failed: \(error.localizedDescription)"

        case .inconsistentState(let recoveryID):
            return "Inconsistent vault state. Recovery ID: \(recoveryID)"
        }
    }
}
