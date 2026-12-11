import Foundation
import SwiftData

@Model
final class Tag {
    @Attribute(.unique)
    var id: UUID

    var name: String
    var tagDescription: String?
    var colorHex: String?
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \ImageTag.tag)
    var imageTags: [ImageTag] = []

    // Images this tag is currently assigned to
    var images: [ArchivedImage] {
        imageTags.filter { !$0.removedByUser }.compactMap { $0.image }
    }

    init(
        id: UUID = UUID(),
        name: String,
        tagDescription: String? = nil,
        colorHex: String? = "#808080",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.tagDescription = tagDescription
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
