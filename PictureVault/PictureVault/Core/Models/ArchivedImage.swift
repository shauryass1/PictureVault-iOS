
import Foundation
import SwiftData

@Model
final class ArchivedImage {
    @Attribute(.unique)
    var id: UUID

    var fileName: String
    var dateImported: Date
    var originalFileSize: Int64
    var width: Int
    var height: Int
    var notes: String

    @Relationship(deleteRule: .nullify, inverse: \Tag.images)
    var tags: [Tag]

    init(
        id: UUID = UUID(),
        fileName: String,
        dateImported: Date = .now,
        originalFileSize: Int64 = 0,
        width: Int = 0,
        height: Int = 0,
        notes: String = "",
        tags: [Tag] = []
    ) {
        self.id = id
        self.fileName = fileName
        self.dateImported = dateImported
        self.originalFileSize = originalFileSize
        self.width = width
        self.height = height
        self.notes = notes
        self.tags = tags
    }
}
