import Foundation

struct ImageImportRequest: Sendable {

    let sourceURL: URL
    let sourceType: ImageSourceType
    let sourceIdentifier: String?
    let originalFileName: String
    let capturedAt: Date?
}
