import Foundation
import SwiftData

enum ImageSourceType: String, Codable {
    case camera, photos, drive, other
}

enum ProcessingStatus: String, Codable {
    case pending, processing, completed, failed
}

enum VaultState: String, Codable {
    case active, pendingImport, pendingDeletion
}

@Model
final class ArchivedImage {
    @Attribute(.unique)
    var id: UUID

    // Files
    var originalStorageKey: String
    var thumbnailStorageKey: String?
    var originalFileName: String
    var fileExtension: String
    var contentType: String?
    var fileSizeBytes: Int64
    var pixelWidth: Int?
    var pixelHeight: Int?

    // Dates
    var importedAt: Date
    var capturedAt: Date?

    // Source and duplicate detection
    var sourceType: ImageSourceType = ImageSourceType.other
    var sourceIdentifier: String?
    var contentSHA256: String?

    // User-authored and generated content
    var notes: String?
    var aiDescription: String?
    var extractedText: String?

    // Location
    var latitude: Double?
    var longitude: Double?

    // Status
    var analysisStatus: ProcessingStatus = ProcessingStatus.pending
    var syncStatus: ProcessingStatus = ProcessingStatus.pending
    var ocrStatus: ProcessingStatus = ProcessingStatus.pending
    var vaultState: VaultState = VaultState.active

    @Relationship(deleteRule: .cascade, inverse: \ImageTag.image)
    var imageTags: [ImageTag] = []

    // Tags currently shown on this image
    var tags: [Tag] {
        imageTags.filter { !$0.removedByUser }.compactMap { $0.tag }
    }

    // The user can always add a tag. The AI never overrides the user.
    func assignTag(_ tag: Tag, origin: TagOrigin) {
        if let link = imageTags.first(where: { $0.tag?.id == tag.id }) {
            if origin == .user {
                link.origin = .user
                link.removedByUser = false
            }
            return
        }
        imageTags.append(ImageTag(tag: tag, origin: origin))
    }

    // Keeps the row, so the AI cannot add this tag again
    func removeTagAsUser(_ tag: Tag) {
        imageTags.first(where: { $0.tag?.id == tag.id })?.removedByUser = true
    }

    init(
        id: UUID = UUID(),
        originalStorageKey: String,
        thumbnailStorageKey: String? = nil,
        originalFileName: String,
        fileExtension: String,
        contentType: String? = nil,
        fileSizeBytes: Int64 = 0,
        pixelWidth: Int? = nil,
        pixelHeight: Int? = nil,
        importedAt: Date = .now,
        capturedAt: Date? = nil,
        sourceType: ImageSourceType = .other,
        sourceIdentifier: String? = nil,
        contentSHA256: String? = nil,
        notes: String? = nil,
    ) {
        self.id = id
        self.originalStorageKey = originalStorageKey
        self.thumbnailStorageKey = thumbnailStorageKey
        self.originalFileName = originalFileName
        self.fileExtension = fileExtension
        self.contentType = contentType
        self.fileSizeBytes = fileSizeBytes
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.importedAt = importedAt
        self.capturedAt = capturedAt
        self.sourceType = sourceType
        self.sourceIdentifier = sourceIdentifier
        self.contentSHA256 = contentSHA256
        self.notes = notes
    }
}
