
import Foundation

@MainActor
struct PhotoImportRequest {
    let sourceURL: URL
    let sourceIdentifier: String?
    let originalFilename: String
    let sourceType: String
    let capturedAt: Date?
    let location: PhotoLocation?
}

@MainActor
enum VaultImportOutcome {
    case imported
    case alreadyPresent
}

@MainActor
protocol VaultImporting {
    func importPhoto(
        _ request: PhotoImportRequest
    ) async throws -> VaultImportOutcome
}

enum VaultImportError: Error, LocalizedError {
    case unsupportedSource(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedSource(let source):
            return "Unsupported image source: \(source)."
        }
    }
}

@MainActor
struct ImageRepositoryVaultImporter: VaultImporting {
    private let repository: any ImageRepositoryProtocol

    init(repository: any ImageRepositoryProtocol) {
        self.repository = repository
    }

    func importPhoto(_ request: PhotoImportRequest) async throws -> VaultImportOutcome {
        guard let sourceType = ImageSourceType(rawValue: request.sourceType) else {
            throw VaultImportError.unsupportedSource(request.sourceType)
        }

        let importRequest = ImageImportRequest(
            sourceURL: request.sourceURL,
            sourceType: sourceType,
            sourceIdentifier: request.sourceIdentifier,
            originalFileName: request.originalFilename,
            capturedAt: request.capturedAt,
            latitude: request.location?.latitude,
            longitude: request.location?.longitude
        )

        switch try await repository.importImage(importRequest) {
        case .imported:
            return .imported
        case .alreadyPresent:
            return .alreadyPresent
        }
    }
}
