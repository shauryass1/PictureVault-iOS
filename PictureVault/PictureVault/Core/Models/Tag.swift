import Foundation
import SwiftData

enum TagValidationError: Error, Equatable {
    case emptyName
    case duplicateName(String)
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

    /// Trims the name and rejects empty names.
    static func normalizedName(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TagValidationError.emptyName
        }
        return trimmed
    }

    init(
        id: UUID = UUID(),
        name: String,
        tagDescription: String? = nil,
        colorHex: String? = "#808080",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) throws {
        self.id = id
        self.name = try Tag.normalizedName(name)
        self.tagDescription = tagDescription
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension ModelContext {

    /// True if another tag already uses this name (ignores case and accents).
    func tagNameExists(_ name: String, excluding tagID: UUID? = nil) throws -> Bool {
        let wanted = try Tag.normalizedName(name)
        let allTags = try fetch(FetchDescriptor<Tag>())
        return allTags.contains {
            $0.id != tagID &&
            $0.name.compare(
                wanted,
                options: [.caseInsensitive, .diacriticInsensitive]
            ) == .orderedSame
        }
    }

    /// Creates a tag. Rejects empty and duplicate names.
    @discardableResult
    func createTag(
        name: String,
        tagDescription: String? = nil,
        colorHex: String? = "#808080"
    ) throws -> Tag {
        let cleaned = try Tag.normalizedName(name)
        if try tagNameExists(cleaned) {
            throw TagValidationError.duplicateName(cleaned)
        }
        let tag = try Tag(name: cleaned, tagDescription: tagDescription, colorHex: colorHex)
        insert(tag)
        return tag
    }

    /// Renames a tag. Rejects empty and duplicate names, and updates `updatedAt`.
    func renameTag(_ tag: Tag, to newName: String) throws {
        let cleaned = try Tag.normalizedName(newName)
        if try tagNameExists(cleaned, excluding: tag.id) {
            throw TagValidationError.duplicateName(cleaned)
        }
        tag.name = cleaned
        tag.updatedAt = .now
    }
}
