import Foundation

struct ImageImportRequest: Sendable {
    let sourceURL: URL
    let sourceType: ImageSourceType
    let sourceIdentifier: String?
    let originalFileName: String
    let capturedAt: Date?
    let latitude: Double?
    let longitude: Double?

    init(
        sourceURL: URL,
        sourceType: ImageSourceType,
        sourceIdentifier: String?,
        originalFileName: String,
        capturedAt: Date?,
        latitude: Double? = nil,
        longitude: Double? = nil
    ) {
        self.sourceURL = sourceURL
        self.sourceType = sourceType
        self.sourceIdentifier = sourceIdentifier
        self.originalFileName = originalFileName
        self.capturedAt = capturedAt
        self.latitude = latitude
        self.longitude = longitude
    }
}
