import Foundation
import SwiftData

enum TagOrigin: String, Codable {
    case user, ai
}

@Model
final class ImageTag {
    @Attribute(.unique)
    var id: UUID

    var origin: TagOrigin = TagOrigin.user
    var removedByUser: Bool = false
    var createdAt: Date = Date.now

    var image: ArchivedImage?
    var tag: Tag?

    init(
        id: UUID = UUID(),
        tag: Tag? = nil,
        origin: TagOrigin = .user,
        removedByUser: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.tag = tag
        self.origin = origin
        self.removedByUser = removedByUser
        self.createdAt = createdAt
    }
}
