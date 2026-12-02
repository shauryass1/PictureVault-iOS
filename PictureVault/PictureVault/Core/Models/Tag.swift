
import Foundation
import SwiftData

@Model
final class Tag {
    @Attribute(.unique)
    var id: UUID

    @Attribute(.unique)
    var name: String

    var colorHex: String
    var dateCreated: Date

    var images: [ArchivedImage]

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#808080",
        dateCreated: Date = .now,
        images: [ArchivedImage] = []
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.dateCreated = dateCreated
        self.images = images
    }
}
