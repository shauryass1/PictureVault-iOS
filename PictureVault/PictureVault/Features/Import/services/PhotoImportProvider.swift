
import Foundation
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers
import _PhotosUI_SwiftUI

struct ImportedPhotoFile: Transferable {
    let url: URL
    let originalFilename: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { received in
            let sourceURL = received.file
            let originalFilename = sourceURL.lastPathComponent

            let fileExtension = sourceURL.pathExtension.isEmpty
                ? "jpg"
                : sourceURL.pathExtension

            let destinationURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(fileExtension)

            try FileManager.default.copyItem(
                at: sourceURL,
                to: destinationURL
            )

            return ImportedPhotoFile(
                url: destinationURL,
                originalFilename: originalFilename.isEmpty
                    ? "Photo.\(fileExtension)"
                    : originalFilename
            )
        }
    }
}

nonisolated struct PhotoImportSource: Identifiable {
    let id: UUID
    let url: URL
    let originalFilename: String
    let sourceIdentifier: String?

    init(
        url: URL,
        originalFilename: String,
        sourceIdentifier: String?
    ) {
        self.id = UUID()
        self.url = url
        self.originalFilename = originalFilename
        self.sourceIdentifier = sourceIdentifier
    }

    var fileExtension: String {
        url.pathExtension
    }

    func cleanup() async throws {
        let url = url
        try await Task.detached(priority: .utility) {
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            try FileManager.default.removeItem(at: url)
        }.value
    }
}

enum PhotosImportError: LocalizedError {
    case unsupportedFile
    case fileNotFound

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "The selected photo could not be imported."
        case .fileNotFound:
            return "The selected photo file could not be found."
        }
    }
}

@MainActor
struct PhotosImportProvider {

    func loadPhoto(
        from item: PhotosPickerItem
    ) async throws -> PhotoImportSource {

        guard let importedFile = try await item.loadTransferable(
            type: ImportedPhotoFile.self
        ) else {
            throw PhotosImportError.unsupportedFile
        }

        let fileExists = await Task.detached {
            FileManager.default.fileExists(atPath: importedFile.url.path)
        }.value
        guard fileExists else {
            throw PhotosImportError.fileNotFound
        }

        return PhotoImportSource(
            url: importedFile.url,
            originalFilename: importedFile.originalFilename,
            sourceIdentifier: item.itemIdentifier
        )
    }
}
