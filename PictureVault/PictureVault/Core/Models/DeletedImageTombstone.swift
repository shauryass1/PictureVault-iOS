import Foundation
import SwiftData

@Model
final class DeletedImageTombstone {
    @Attribute(.unique)
    var id: UUID

    var sourceType: ImageSourceType
    var sourceIdentifier: String?
    var contentSHA256: String?
    var deletedAt: Date

    init(
        id: UUID = UUID(),
        sourceType: ImageSourceType,
        sourceIdentifier: String?,
        contentSHA256: String?,
        deletedAt: Date = .now
    ) {
        self.id = id
        self.sourceType = sourceType
        self.sourceIdentifier = sourceIdentifier
        self.contentSHA256 = contentSHA256
        self.deletedAt = deletedAt
    }
}
