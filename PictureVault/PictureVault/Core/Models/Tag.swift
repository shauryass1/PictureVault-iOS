import Foundation
import SwiftData

enum TagValidationError: Error, Equatable {
    case emptyName
}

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
    ) throws {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else {
            throw TagValidationError.emptyName
        }
        self.id = id
        self.name = normalizedName
        self.tagDescription = tagDescription
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
